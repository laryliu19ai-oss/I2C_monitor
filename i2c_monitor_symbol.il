/* ============================================================
 *  i2c_monitor_symbol.il  (v3 - fix "pin" layer not in techfile)
 * ------------------------------------------------------------
 *  在 Cadence Virtuoso CIW 執行:
 *      load("/mnt/c/Antgravity/I2C/i2c_monitor_symbol.il")
 *      i2cMonCreateSymbol("BVU025_Lary")
 * ============================================================ */

procedure( i2cMonAddPin( cv name dir edgeX y stub )
  let( ( tipX fig net term lblX lblJust dirStr )
    if( dir == 'input then
        tipX    = edgeX - stub
        lblX    = edgeX + 0.0625
        lblJust = "lowerLeft"
        dirStr  = "input"
    else
        tipX    = edgeX + stub
        lblX    = edgeX - 0.0625
        lblJust = "lowerRight"
        dirStr  = "output"
    )
    ; pin stub 線：改用 "device" "drawing"，不依賴 PDK 專屬 layer
    fig = dbCreateLine( cv list("device" "drawing") list( tipX:y  edgeX:y ) )
    unless( fig error("dbCreateLine 失敗，layer device/drawing 可能也不存在") )

    ; net → term → pin
    net  = dbCreateNet( cv name )
    term = dbCreateTerm( net name dirStr )
    dbCreatePin( term fig )

    ; pin 名稱標籤
    dbCreateLabel( cv list("annotate" "drawing") lblX:y
                   name lblJust "R0" "stick" 0.0625 )
  )
)

procedure( i2cMonCreateSymbol( libName )
  let( ( cv inPins outPins pitch stub bodyL bodyR n h y )

    inPins  = list( "scl" "sda" )
    outPins = list( "addr" "rw" "data" "valid"
                    "is_addr" "ack" "start" "stop" )

    pitch = 0.2500
    stub  = 0.2500
    bodyL = 0.0000
    bodyR = 1.5000

    cv = dbOpenCellViewByType( libName "i2c_monitor" "symbol"
                               "schematicSymbol" "w" )
    unless( cv error("無法開啟 cellview，請確認 library '%s' 存在" libName) )

    n = max( length(inPins) length(outPins) )
    h = (n + 1) * pitch

    ; 本體方框
    dbCreateRect( cv list("device" "drawing") list( bodyL:0.0  bodyR:h ) )

    ; 左側輸入 pin
    y = h - pitch
    foreach( name inPins
        i2cMonAddPin( cv name 'input  bodyL y stub )
        y = y - pitch
    )

    ; 右側輸出 pin
    y = h - pitch
    foreach( name outPins
        i2cMonAddPin( cv name 'output bodyR y stub )
        y = y - pitch
    )

    ; cell 名稱與例化名標籤
    dbCreateLabel( cv list("annotate" "drawing") (bodyR/2.0):(h/2.0)
                   "i2c_monitor" "centerCenter" "R0" "stick" 0.0625 )
    dbCreateLabel( cv list("annotate" "drawing") (bodyR/2.0):(h+0.0625)
                   "[@instanceName]" "centerCenter" "R0" "stick" 0.0625 )

    ; selection box
    dbCreateRect( cv list("instance" "drawing") list( bodyL:0.0 bodyR:h ) )

    dbSave( cv )
    dbClose( cv )
    printf( "[OK] i2c_monitor symbol 已建立於 library: %s\n" libName )
    t
  )
)
