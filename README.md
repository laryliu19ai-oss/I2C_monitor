# I2C Bus Monitor (SystemVerilog) 模擬環境使用說明

本專案實作了一個行為級 (Behavioral) 的 I2C 匯流排監聽器 (I2C Bus Monitor)。它可以即時解碼 I2C 實體訊號線 `scl` 與 `sda` 上的資料，並輸出解碼後的地址、讀寫狀態、資料位元組、ACK/NACK 狀態以及交易起始與終止脈衝。

---

## 檔案結構
*   **`i2c_monitor.sv`**：I2C 監聽器設計模組。
*   **`tb_i2c_monitor.sv`**：模擬 I2C Master 與 Slave 傳輸的測試平台 (Testbench)，包含波形 (VCD) 導出代碼。
*   **`README.md`**：本說明文件。

---

## 步驟 1：安裝免費模擬工具 (WSL 終端機)
請在您的 WSL 終端機中執行以下指令安裝 **Icarus Verilog** (Verilog 編譯與模擬器) 和 **GTKWave** (波形檢視器)：

```bash
sudo apt update
sudo apt install -y iverilog gtkwave
```
*(安裝時需輸入您的 WSL 帳號密碼)*

---

## 步驟 2：編譯與執行模擬
請在專案目錄 `/mnt/c/Antgravity/I2C` 中執行以下指令：

1. **編譯 SystemVerilog 檔案**：
    ```bash
    iverilog -g2012 -o tb_i2c_monitor.vvp i2c_monitor.sv tb_i2c_monitor.sv
    ```
    *   `-g2012`：啟用 SystemVerilog 2012 語法支援。
    *   `-o tb_i2c_monitor.vvp`：輸出編譯後的模擬檔名。

2. **執行模擬**：
    ```bash
    vvp tb_i2c_monitor.vvp
    ```
    執行後，終端機會印出解碼資訊，並在專案資料夾下生成 **`tb_i2c_monitor.vcd`** 波形檔。

---

## 步驟 3：使用 GTKWave 檢視波形
在 WSL 終端機執行：
```bash
gtkwave tb_i2c_monitor.vcd
```
WSL2 會自動開啟 GTKWave 的 GUI 圖形視窗。

### 如何看懂波形 (Waveform Guide)
1.  **載入訊號**：
    *   在左側的 **SST 樹狀目錄** 中點擊展開 `tb_i2c_monitor`。
    *   點選 **`u_monitor`**，下方會出現該模組的所有訊號線。
    *   選取訊號（建議包含 `scl`, `sda`, `start`, `stop`, `valid`, `is_addr`, `addr`, `rw`, `data`, `ack`），點擊下方 **`Insert`** 按鈕拉入右方波形圖中。
2.  **解讀波形訊號意義**：
    *   **`scl` & `sda`**：I2C 實體訊號線。可以觀察到資料是在 `scl` 低電平時改變，高電平時保持穩定。
    *   **`start` (脈衝)**：代表交易開始。當偵測到 `scl` 為高電平且 `sda` 發生下降沿時，會產生一個寬度約 `5ns` 的高電平脈衝。
    *   **`stop` (脈衝)**：代表交易結束。當偵測到 `scl` 為高電平且 `sda` 發生上升沿時，會產生一個寬度約 `5ns` 的高電平脈衝。
    *   **`valid` (脈衝)**：指示解碼輸出有效。在每個 byte 的第 9 個 `scl` 高電平週期（ACK/NACK 階段）拉高，隨後在 `scl` 下降沿拉低。
    *   **`is_addr`**：區分有效解碼的內容：
        *   若 `is_addr = 1`（與 `valid` 同步拉高）：此時解碼輸出為 **位址資訊**。請看 `addr`（7-bit 目標位址）與 `rw`（0=寫入，1=讀取）。
        *   若 `is_addr = 0`（與 `valid` 同步拉高）：此時解碼輸出為 **資料資訊**。請看 `data`（8-bit 傳輸資料位元組）。
    *   **`ack`**：顯示該位元組傳輸的回應狀態，與 `valid` 同步更新：
        *   `0` 代表 **ACK**（接收端有拉低 `sda`）。
        *   `1` 代表 **NACK**（接收端未拉低 `sda`，維持高電平）。
