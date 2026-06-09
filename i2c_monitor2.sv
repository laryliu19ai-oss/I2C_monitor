`timescale 1ns/1ps

module i2c_monitor2 (
    input  logic       scl,       // I2C SCL line
    input  logic       sda,       // I2C SDA line
    
    output logic [7:0] addr,      // Decoded 8-bit address (includes 7-bit address and R/W)
    output logic       rw,        // Decoded R/W bit (0 = Write, 1 = Read)
    output logic [7:0] data,      // Decoded data byte
    output logic       valid,     // Output valid pulse (aligned with the 9th SCL pulse)
    output logic       is_addr,   // 1 represents address phase, 0 represents data phase
    output logic       ack,       // Captured ACK status (0 = ACK, 1 = NACK)
    output logic       start,     // Pulse for detected START or Repeated START condition
    output logic       stop       // Pulse for detected STOP condition
);

    // Internal variable tracking if the current transaction has started
    logic has_started = 1'b0;

    // Helper function: Convert 8-bit value to uppercase hex string (ensures uppercase output across all compilers)
    function automatic string to_hex_upper(input logic [7:0] val);
        byte char_high, char_low;
        char_high = (val[7:4] < 10) ? ("0" + val[7:4]) : ("A" + (val[7:4] - 10));
        char_low  = (val[3:0] < 10) ? ("0" + val[3:0]) : ("A" + (val[3:0] - 10));
        return $sformatf("%c%c", char_high, char_low);
    endfunction

    // Helper task: Decode a single byte (8 data bits + 1 ACK bit)
    task automatic monitor_byte(output logic [7:0] byte_out, output logic ack_out);
        for (int i = 7; i >= 0; i--) begin
            @(posedge scl);
            byte_out[i] = sda;
        end
        // 9th clock posedge: Sample ACK/NACK bit
        @(posedge scl);
        ack_out = sda;
    endtask

    initial begin
        // Initialize all output signals
        addr      = 8'd0;
        rw        = 1'b0;
        data      = 8'd0;
        valid     = 1'b0;
        is_addr   = 1'b0;
        ack       = 1'b0;
        start     = 1'b0;
        stop      = 1'b0;
        
        forever begin
            if (!has_started) begin
                // Wait for START condition (SDA falls while SCL is high)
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
            
            // Trigger START pulse and display message
            start = 1'b1;
            $display("[I2C_MONITOR] >>> START <<<");
            #5000;
            start = 1'b0;
            
            // Use fork-join_any to concurrently decode data and detect abort/stop conditions
            fork
                begin : tx_thread
                    logic [7:0] addr_byte;
                    logic       addr_ack;
                    
                    // 1. Decode the first byte (Address + R/W)
                    monitor_byte(addr_byte, addr_ack);
                    
                    addr    = addr_byte;      // Directly output full 8-bit address (e.g. 8'h99)
                    rw      = addr_byte[0];   // Retain separate rw output (0=Write, 1=Read)
                    ack     = addr_ack;
                    is_addr = 1'b1;
                    valid   = 1'b1;
                    
                    // Display uppercase address info
                    $display("[I2C_MONITOR] ADDR = 8'h%s (%s) [ACK=%b]", to_hex_upper(addr), (rw ? "READ" : "WRITE"), ack);
                    
                    // Pull valid low on SCL negedge, matching the SCL high period duration
                    @(negedge scl);
                    valid   = 1'b0;
                    
                    // 2. Continuously decode subsequent data bytes
                    forever begin
                        logic [7:0] data_byte;
                        logic       data_ack;
                        
                        monitor_byte(data_byte, data_ack);
                        
                        data    = data_byte;
                        ack     = data_ack;
                        is_addr = 1'b0;
                        valid   = 1'b1;
                        
                        // Display uppercase data info
                        $display("[I2C_MONITOR] DATA = 8'h%s [ACK=%b]", to_hex_upper(data), ack);
                        
                        @(negedge scl);
                        valid   = 1'b0;
                    end
                end
                
                begin : abort_thread
                    fork
                        // Monitor for STOP condition (SDA rises while SCL is high)
                        begin
                            logic local_stop;
                            local_stop = 1'b0;
                            while (!local_stop) begin
                                @(posedge sda);
                                if (scl === 1'b1) begin
                                    stop = 1'b1;
                                    $display("[I2C_MONITOR] <<< STOP >>>");
                                    #5000;
                                    stop = 1'b0;
                                    has_started = 1'b0;
                                    local_stop = 1'b1;
                                end
                            end
                        end
                        
                        // Monitor for Repeated START condition (SDA falls while SCL is high)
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
            
            // Kill the transaction decoding thread once STOP or Repeated START occurs
            disable fork;
        end
    end

endmodule
