// i2c_monitor_stub.v
// 僅用於 Cadence Virtuoso 自動生 symbol：只含 port 宣告，無行為碼。
// 請勿用於模擬或合成。
`timescale 1ns/1ps
module i2c_monitor (
    input  wire       scl,
    input  wire       sda,
    output wire [6:0] addr,
    output wire       rw,
    output wire [7:0] data,
    output wire       valid,
    output wire       is_addr,
    output wire       ack,
    output wire       start,
    output wire       stop
);
endmodule
