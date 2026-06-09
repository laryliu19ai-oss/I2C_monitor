`timescale 1ns/1ps

module i2c_monitor (
    input  logic       scl,       // I2C SCL 訊號線
    input  logic       sda,       // I2C SDA 訊號線
    
    output logic [6:0] addr,      // 解碼後的 7-bit 位址
    output logic       rw,        // 解碼後的讀寫位元 (0 = 寫, 1 = 讀)
    output logic [7:0] data,      // 解碼後的資料位元組
    output logic       valid,     // 輸出有效脈衝 (與 SCL 第 9 個脈衝同步)
    output logic       is_addr,   // 1 代表解碼值為位址與 R/W，0 代表為資料位元組
    output logic       ack,       // 擷取到的 ACK 狀態 (0 = ACK, 1 = NACK)
    output logic       start,     // 偵測到 START 或 Repeated START 的脈衝
    output logic       stop       // 偵測到 STOP 的脈衝
);

    // 內部變數，追蹤當前交易是否已啟動
    logic has_started = 1'b0;

    // 輔助 Task：解碼單一位元組 (8 個資料位元 + 1 個 ACK 位元)
    task automatic monitor_byte(output logic [7:0] byte_out, output logic ack_out);
        for (int i = 7; i >= 0; i--) begin
            @(posedge scl);
            byte_out[i] = sda;
        end
        // 第 9 個時脈上升沿：採樣 ACK/NACK 位元
        @(posedge scl);
        ack_out = sda;
    endtask

    initial begin
        // 初始化所有輸出訊號
        addr      = 7'd0;
        rw        = 1'b0;
        data      = 8'd0;
        valid     = 1'b0;
        is_addr   = 1'b0;
        ack       = 1'b0;
        start     = 1'b0;
        stop      = 1'b0;
        
        forever begin
            if (!has_started) begin
                // 等待 START 條件 (SCL 為高電平時，SDA 發生下降沿)
                logic local_start;
                local_start = 1'b0;
                while (!local_start) begin
                    @(negedge sda);
                    if (scl === 1'b1) begin
                        has_started = 1'b1;
                        local_start = 1'b1;
                    end
                end
            end
            
            // 觸發 START 脈衝 (寬度 5us，GTKWave 可清楚辨識)
            start = 1'b1;
            #5000;
            start = 1'b0;
            
            // 使用 fork-join_any 同時進行資料傳輸解碼與中斷條件偵測
            fork
                begin : tx_thread
                    logic [7:0] addr_byte;
                    logic       addr_ack;
                    
                    // 1. 解碼第一個位元組（位址 + R/W）
                    monitor_byte(addr_byte, addr_ack);
                    
                    addr    = addr_byte[7:1];
                    rw      = addr_byte[0];
                    ack     = addr_ack;
                    is_addr = 1'b1;
                    valid   = 1'b1;
                    
                    // 在 SCL 下降沿將 valid 拉低，使其寬度與 SCL 高電平週期一致
                    @(negedge scl);
                    valid   = 1'b0;
                    
                    // 2. 持續解碼後續的資料位元組
                    forever begin
                        logic [7:0] data_byte;
                        logic       data_ack;
                        
                        monitor_byte(data_byte, data_ack);
                        
                        data    = data_byte;
                        ack     = data_ack;
                        is_addr = 1'b0;
                        valid   = 1'b1;
                        
                        @(negedge scl);
                        valid   = 1'b0;
                    end
                end
                
                begin : abort_thread
                    fork
                        // 監聽 STOP 條件 (SCL 為高電平時，SDA 發生上升沿)
                        begin
                            logic local_stop;
                            local_stop = 1'b0;
                            while (!local_stop) begin
                                @(posedge sda);
                                if (scl === 1'b1) begin
                                    stop = 1'b1;
                                    #5000; // 寬度 5us，GTKWave 可清楚辨識
                                    stop = 1'b0;
                                    has_started = 1'b0;
                                    local_stop = 1'b1;
                               end
                            end
                        end
                        
                        // 監聽 Repeated START 條件 (SCL 為高電平時，SDA 發生下降沿)
                        begin
                            logic local_rstart;
                            local_rstart = 1'b0;
                            while (!local_rstart) begin
                                @(negedge sda);
                                if (scl === 1'b1) begin
                                    has_started = 1'b1;
                                    local_rstart = 1'b1;
                                end
                            end
                        end
                    join_any
                end
            join_any
            
            // 一旦 abort_thread 結束（即發生 STOP 或 Repeated START），
            // 就會強制結束 tx_thread，並進入下一個 transaction 循環。
            disable fork;
        end
    end

endmodule
