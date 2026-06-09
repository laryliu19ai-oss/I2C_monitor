`timescale 1ns/1ps

module tb_i2c_monitor;

    // 測試平台實體訊號線
    logic scl;
    logic sda;
    
    // 監聽器輸出訊號
    logic [6:0] addr;
    logic       rw;
    logic [7:0] data;
    logic       valid;
    logic       is_addr;
    logic       ack;
    logic       start;
    logic       stop;
    
    // 實例化 I2C 監聽器
    i2c_monitor u_monitor (
        .scl(scl),
        .sda(sda),
        .addr(addr),
        .rw(rw),
        .data(data),
        .valid(valid),
        .is_addr(is_addr),
        .ack(ack),
        .start(start),
        .stop(stop)
    );

    // 模擬 I2C 匯流排的上拉電阻 (Wired-AND)
    tri1 scl_bus;
    tri1 sda_bus;
    
    logic master_scl_out;
    logic master_sda_out;
    logic slave_sda_out;
    
    // 驅動邏輯：輸出為 0 時拉低，輸出為 1 時放開 (高阻抗 z) 讓上拉電阻拉高
    assign scl_bus = (master_scl_out === 1'b0) ? 1'b0 : 1'bz;
    assign sda_bus = (master_sda_out === 1'b0 || slave_sda_out === 1'b0) ? 1'b0 : 1'bz;
    
    // 監聽器觀察匯流排
    assign scl = scl_bus;
    assign sda = sda_bus;

    // 半週期延遲定義 (5us，對應 100kHz Standard-mode I2C)
    localparam time T_HALF = 5000;
    
    // ==========================================
    // Master 輔助 Tasks
    // ==========================================
    
    // 產生 START 條件
    task i2c_start();
        master_sda_out = 1'b1;
        master_scl_out = 1'b1;
        #T_HALF;
        master_sda_out = 1'b0; // SCL 為高時，SDA 下降
        #T_HALF;
        master_scl_out = 1'b0; // SCL 下降
        #T_HALF;
    endtask
    
    // 產生 STOP 條件
    task i2c_stop();
        master_sda_out = 1'b0;
        #T_HALF;
        master_scl_out = 1'b1; // SCL 先上升
        #T_HALF;
        master_sda_out = 1'b1; // SCL 為高時，SDA 上升
        #T_HALF;
    endtask
    
    // Master 寫入一個位元組，並在第 9 週期採樣 ACK
    task i2c_write_byte(input logic [7:0] byte_val, output logic ack_val);
        for (int i = 7; i >= 0; i--) begin
            master_sda_out = byte_val[i];
            #T_HALF;
            master_scl_out = 1'b1;
            #(T_HALF * 2);
            master_scl_out = 1'b0;
            #T_HALF;
        end
        // 釋放 Master SDA，讓 Slave 能夠拉低 ACK
        master_sda_out = 1'b1; 
        #T_HALF;
        master_scl_out = 1'b1;
        #T_HALF;
        ack_val = sda; // 採樣 ACK/NACK (0 = ACK, 1 = NACK)
        #T_HALF;
        master_scl_out = 1'b0;
        #T_HALF;
    endtask
    
    // Master 讀取一個位元組，並發送 ACK/NACK
    task i2c_read_byte(input logic send_ack, output logic [7:0] byte_val);
        master_sda_out = 1'b1; // 釋放 SDA
        for (int i = 7; i >= 0; i--) begin
            #T_HALF;
            master_scl_out = 1'b1;
            #T_HALF;
            byte_val[i] = sda; // 採樣匯流排資料
            #T_HALF;
            master_scl_out = 1'b0;
            #T_HALF;
        end
        // Master 發送 ACK (0) 或 NACK (1)
        master_sda_out = send_ack ? 1'b0 : 1'b1;
        #T_HALF;
        master_scl_out = 1'b1;
        #(T_HALF * 2);
        master_scl_out = 1'b0;
        #T_HALF;
        master_sda_out = 1'b1; // 釋放 SDA
    endtask

    // ==========================================
    // Slave 輔助 Tasks
    // ==========================================
    
    // 模擬 Slave 產生 ACK 回應
    task slave_ack();
        repeat (8) @(negedge scl); // 等待前 8 個位元傳完
        slave_sda_out = 1'b0;      // 拉低 SDA 作為 ACK
        @(negedge scl);            // 第 9 個 SCL 結束後釋放
        slave_sda_out = 1'b1;
    endtask
    
    // 模擬 Slave 傳送讀取資料
    task slave_respond_read(input logic [7:0] data_val);
        for (int i = 7; i >= 0; i--) begin
            slave_sda_out = data_val[i];
            @(negedge scl); // 當 SCL 為低電平時更新 SDA 資料
        end
        slave_sda_out = 1'b1; // 釋放 SDA 以便接收 Master 的 ACK/NACK
    endtask

    // Helper function: Convert 8-bit value to uppercase hex string (ensures uppercase output across all compilers)
    function automatic string to_hex_upper(input logic [7:0] val);
        byte char_high, char_low;
        char_high = (val[7:4] < 10) ? ("0" + val[7:4]) : ("A" + (val[7:4] - 10));
        char_low  = (val[3:0] < 10) ? ("0" + val[3:0]) : ("A" + (val[3:0] - 10));
        return $sformatf("%c%c", char_high, char_low);
    endfunction

    // ==========================================
    // 監聽器輸出驗證列印 (使用純 ASCII 避免終端機亂碼)
    // ==========================================
    always @(posedge valid) begin
        #1; // 微小延遲確保訊號穩定
        if (is_addr) begin
            $display("[MONITOR @ %0t ns] DETECTED ADDRESS PHASE: ADDR=7'h%s, R/W=%s, ACK=%b", 
                     $time, to_hex_upper({1'b0, addr}), (rw ? "READ" : "WRITE"), ack);
        end else begin
            $display("[MONITOR @ %0t ns] DETECTED DATA PHASE: DATA=8'h%s, ACK=%b", 
                     $time, to_hex_upper(data), ack);
        end
    end
    
    always @(posedge start) begin
        $display("[MONITOR @ %0t ns] >>> DETECTED START / REPEATED START CONDITION <<<", $time);
    end
    
    always @(posedge stop) begin
        $display("[MONITOR @ %0t ns] <<< DETECTED STOP CONDITION >>>", $time);
    end

    // ==========================================
    // 測試流程
    // ==========================================
    logic rx_ack;
    logic [7:0] rx_data;
    
    initial begin
        // 導出波形檔案。
        //   - VCS + Verdi 流程：用 +define+FSDB 編譯，輸出 .fsdb 供 Verdi 檢視。
        //   - Icarus Verilog 流程：預設輸出 .vcd 供 GTKWave 檢視。
`ifdef FSDB
        $fsdbDumpfile("tb_i2c_monitor.fsdb");
        $fsdbDumpvars(0, tb_i2c_monitor);
`else
        $dumpfile("tb_i2c_monitor.vcd");
        $dumpvars(0, tb_i2c_monitor);
`endif
        
        // 初始拉高（釋放匯流排）
        master_scl_out = 1'b1;
        master_sda_out = 1'b1;
        slave_sda_out  = 1'b1;
        #10000;
        
        $display("==================================================");
        $display("            開始 I2C 監聽器 重新設計測試");
        $display("==================================================");

        // ------------------------------------------
        // 測試 1: 循序暫存器寫入測試 (Sequential Write)
        // 寫入位址 7'h2A，連續寫入 8'h00, 8'hAA, 8'h55, 8'h00, 8'hFF
        // ------------------------------------------
        $display("\n[PATTERN 1] Sequential Write to Target Addr 7'h2A...");
        i2c_start();
        
        // 傳送寫入位址 byte: 7'h2A << 1 | 0 = 8'h54
        fork
            i2c_write_byte(8'h54, rx_ack);
            slave_ack();
        join
        
        // 傳送暫存器位址 8'h00
        fork
            i2c_write_byte(8'h00, rx_ack);
            slave_ack();
        join
        
        // 傳送特殊測試資料 (AA, 55, 00, FF)
        fork
            i2c_write_byte(8'hAA, rx_ack);
            slave_ack();
        join
        
        fork
            i2c_write_byte(8'h55, rx_ack);
            slave_ack();
        join
        
        fork
            i2c_write_byte(8'h00, rx_ack);
            slave_ack();
        join
        
        fork
            i2c_write_byte(8'hFF, rx_ack);
            slave_ack();
        join
        
        i2c_stop();
        #20000;
        
        // ------------------------------------------
        // 測試 2: 多位元組連續讀取測試 (Multi-byte Read)
        // 讀取位址 7'h1C，讀取資料 8'h11 (ACK), 8'h22 (ACK), 8'h33 (NACK)
        // ------------------------------------------
        $display("\n[PATTERN 2] Multi-byte Read from Addr 7'h1C...");
        i2c_start();
        
        // 傳送讀取位址 byte: 7'h1C << 1 | 1 = 8'h39
        fork
            i2c_write_byte(8'h39, rx_ack);
            slave_ack();
        join
        
        // 讀取第 1 個位元組: 8'h11 (Master 回應 ACK)
        fork
            i2c_read_byte(1'b1, rx_data); 
            slave_respond_read(8'h11);
        join
        
        // 讀取第 2 個位元組: 8'h22 (Master 回應 ACK)
        fork
            i2c_read_byte(1'b1, rx_data); 
            slave_respond_read(8'h22);
        join
        
        // 讀取第 3 個位元組: 8'h33 (Master 回應 NACK 結束讀取)
        fork
            i2c_read_byte(1'b0, rx_data); 
            slave_respond_read(8'h33);
        join
        
        i2c_stop();
        #20000;

        // ------------------------------------------
        // 測試 3: 暫存器讀取交易測試 (Write-then-Read via Repeated START)
        // 寫入位址 7'h4B 暫存器 8'hFE -> Repeated START -> 讀取位址 7'h4B 資料 8'hCD, 8'hEF
        // ------------------------------------------
        $display("\n[PATTERN 3] Register Read via Repeated START to Addr 7'h4B...");
        i2c_start();
        
        // 傳送寫入位址 byte: 7'h4B << 1 | 0 = 8'h96
        fork
            i2c_write_byte(8'h96, rx_ack);
            slave_ack();
        join
        
        // 寫入暫存器位址 8'hFE
        fork
            i2c_write_byte(8'hFE, rx_ack);
            slave_ack();
        join
        
        // 重複啟動 (Repeated START)
        i2c_start();
        
        // 傳送讀取位址 byte: 7'h4B << 1 | 1 = 8'h97
        fork
            i2c_write_byte(8'h97, rx_ack);
            slave_ack();
        join
        
        // 讀取第 1 位元組: 8'hCD (Master ACK)
        fork
            i2c_read_byte(1'b1, rx_data);
            slave_respond_read(8'hCD);
        join
        
        // 讀取第 2 位元組: 8'hEF (Master NACK)
        fork
            i2c_read_byte(1'b0, rx_data);
            slave_respond_read(8'hEF);
        join
        
        i2c_stop();
        #20000;

        // ------------------------------------------
        // 測試 4: 從機不存在測試 (Device NACK)
        // 寫入位址 7'h7F，沒有從機 ACK (NACK) -> Master 立即 STOP
        // ------------------------------------------
        $display("\n[PATTERN 4] Non-existent Device Test to Addr 7'h7F...");
        i2c_start();
        
        // 傳送寫入位址 byte: 7'h7F << 1 | 0 = 8'hFE
        // 故意不並行執行 slave_ack()，模擬沒有從機拉低 SDA 的情況
        i2c_write_byte(8'hFE, rx_ack); 
        
        i2c_stop();
        #20000;

        $display("\n==================================================");
        $display("            I2C 監聽器 重新設計測試結束");
        $display("==================================================");
        $finish;
    end

endmodule
