/* i2c_monitor_diag.il
 * 診斷 symbol 建立失敗原因
 * 在 CIW 執行: load("/mnt/c/Antgravity/I2C/i2c_monitor_diag.il")
 */
procedure( i2cMonDiag( libName )
  let( ( cv fig net term pin )

    printf("--- Step 1: 開啟 cellview ---\n")
    cv = dbOpenCellViewByType( libName "i2c_diag" "symbol" "schematicSymbol" "w" )
    printf("  cv   = %L\n" cv)
    unless( cv error("cellview 開啟失敗，請確認 library 名稱") )

    printf("--- Step 2: 建立 line (pin stub) ---\n")
    fig = dbCreateLine( cv list("pin" "drawing") list( -0.25:0.5  0.0:0.5 ) )
    printf("  fig  = %L\n" fig)

    printf("--- Step 3: dbCreateNet ---\n")
    net = dbCreateNet( cv "scl" )
    printf("  net  = %L\n" net)

    printf("--- Step 4: dbCreateTerm ---\n")
    term = dbCreateTerm( net "scl" "input" )
    printf("  term = %L\n" term)

    printf("--- Step 5: dbCreatePin(term fig) ---\n")
    pin = dbCreatePin( term fig )
    printf("  pin  = %L\n" pin)

    dbSave( cv )
    dbClose( cv )
    printf("--- 完成，請回報各 step 的輸出值 ---\n")
  )
)
