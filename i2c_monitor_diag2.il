/* i2c_monitor_diag2.il
 * 同時測試三種 pin 建立方式，找出哪種在此環境有效
 * 在 CIW 執行: load("/mnt/c/Antgravity/I2C/i2c_monitor_diag2.il")
 *             i2cMonDiag2("BVU025_Lary")
 */
procedure( i2cMonDiag2( libName )
  let( ( cv fig1 fig2 fig3 net term )

    cv = dbOpenCellViewByType( libName "i2c_diag2" "symbol" "schematicSymbol" "w" )
    printf("cv = %L\n" cv)
    unless( cv error("cellview 失敗") )

    ; ---- 確認 device/drawing layer 可用 ----
    fig1 = dbCreateLine( cv list("device" "drawing") list( -0.25:1.0  0.0:1.0 ) )
    printf("fig1 (device/drawing line) = %L\n" fig1)

    fig2 = dbCreateLine( cv list("device" "drawing") list( -0.25:0.75  0.0:0.75 ) )
    fig3 = dbCreateLine( cv list("device" "drawing") list( -0.25:0.5   0.0:0.5  ) )

    ; ---- 方法 A: dbCreateNet → dbCreateTerm → dbCreatePin(term fig) ----
    printf("\n[方法 A] net→term→pin...\n")
    net = dbCreateNet( cv "scl" )
    printf("  net  = %L\n" net)
    when( net
      term = dbCreateTerm( net "scl" "input" )
      printf("  term = %L\n" term)
      when( term && fig1
        printf("  呼叫 dbCreatePin(term fig1)...\n")
        errset( dbCreatePin( term fig1 ) )
        printf("  完成 (若上方有 *Error* 代表方法 A 失敗)\n")
      )
    )

    ; ---- 方法 B: schCreatePin(cv name dir x y) ----
    printf("\n[方法 B] schCreatePin...\n")
    errset(
      let( (p)
        p = schCreatePin( cv "sda" "input" 0.0 0.75 )
        printf("  schCreatePin 結果 = %L\n" p)
      )
    )

    ; ---- 方法 C: dbCreatePin(cv fig name) 三引數形式 ----
    printf("\n[方法 C] dbCreatePin(cv fig name)...\n")
    errset(
      let( (p)
        p = dbCreatePin( cv fig3 "rw" )
        printf("  dbCreatePin(cv fig name) 結果 = %L\n" p)
      )
    )

    dbSave( cv )
    dbClose( cv )
    printf("\n=== 診斷完成，請把上方全部輸出貼給我 ===\n")
  )
)
