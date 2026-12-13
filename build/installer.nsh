; Identidade do SindiHoje no instalador. O electron-builder inclui este arquivo antes das telas.
; As imagens saem de scripts/build-instalador-windows.mjs, no repositório SindiHoje:
; build/instalador/logo-<escala>.bmp e cabecalho-<escala>.bmp, uma para cada escala de tela
; do Windows (100% a 300%), carregadas no tamanho exato, sem esticar.

!include LogicLib.nsh
!include nsDialogs.nsh
!include WinMessages.nsh

; Nítido em telas com escala acima de 100% (sem isso o Windows amplia a janela inteira e borra).
ManifestDPIAware true

; A letra do Windows em vez da antiga do NSIS.
SetFont "Segoe UI" 9

; Fundo claro e texto em grafite, como no app (#F8FBFA e #1C2726).
!define MUI_BGCOLOR "F8FBFA"
!define MUI_TEXTCOLOR "1C2726"

; A escala da tela em %, arredondada para baixo numa das escalas que têm imagem.
!macro shEscala RESULTADO
  System::Call 'user32::GetDC(p 0) p .r1'
  System::Call 'gdi32::GetDeviceCaps(p r1, i 88) i .r0'
  System::Call 'user32::ReleaseDC(p 0, p r1)'
  IntOp $0 $0 * 100
  IntOp $0 $0 / 96
  StrCpy ${RESULTADO} 100
  ${If} $0 >= 125
    StrCpy ${RESULTADO} 125
  ${EndIf}
  ${If} $0 >= 150
    StrCpy ${RESULTADO} 150
  ${EndIf}
  ${If} $0 >= 175
    StrCpy ${RESULTADO} 175
  ${EndIf}
  ${If} $0 >= 200
    StrCpy ${RESULTADO} 200
  ${EndIf}
  ${If} $0 >= 250
    StrCpy ${RESULTADO} 250
  ${EndIf}
  ${If} $0 >= 300
    StrCpy ${RESULTADO} 300
  ${EndIf}
!macroend

; Extrai a imagem da escala para DESTINO (o File não aceita caminho em variável).
!macro shExtrair NOME ESCALA DESTINO
  ${Switch} ${ESCALA}
    ${Case} 125
      File "/oname=${DESTINO}" "${BUILD_RESOURCES_DIR}\instalador\${NOME}-125.bmp"
      ${Break}
    ${Case} 150
      File "/oname=${DESTINO}" "${BUILD_RESOURCES_DIR}\instalador\${NOME}-150.bmp"
      ${Break}
    ${Case} 175
      File "/oname=${DESTINO}" "${BUILD_RESOURCES_DIR}\instalador\${NOME}-175.bmp"
      ${Break}
    ${Case} 200
      File "/oname=${DESTINO}" "${BUILD_RESOURCES_DIR}\instalador\${NOME}-200.bmp"
      ${Break}
    ${Case} 250
      File "/oname=${DESTINO}" "${BUILD_RESOURCES_DIR}\instalador\${NOME}-250.bmp"
      ${Break}
    ${Case} 300
      File "/oname=${DESTINO}" "${BUILD_RESOURCES_DIR}\instalador\${NOME}-300.bmp"
      ${Break}
    ${Default}
      File "/oname=${DESTINO}" "${BUILD_RESOURCES_DIR}\instalador\${NOME}-100.bmp"
  ${EndSwitch}
!macroend

; Move e redimensiona um controle (em pixels, relativos à janela de dentro).
!macro shPosicionar HWND X Y L A
  System::Call 'user32::SetWindowPos(p ${HWND} , p 0, i ${X}, i ${Y}, i ${L}, i ${A}, i 0x14)'
!macroend

; O S do cabeçalho, no tamanho da escala, à direita e no meio da faixa clara.
!macro shCabecalho UN
  Function ${UN}shCabecalho
    Push $0
    Push $1
    Push $2
    Push $3
    Push $4
    Push $5
    Push $6
    !insertmacro shEscala $6
    !insertmacro shExtrair cabecalho $6 "$PLUGINSDIR\sh-cabecalho.bmp"
    ; A faixa do cabeçalho, nas coordenadas da janela.
    System::Call '*(i,i,i,i) p .r1'
    System::Call 'user32::GetWindowRect(p $mui.Header.Background , p r1)'
    System::Call 'user32::MapWindowPoints(p 0, p $HWNDPARENT, p r1, i 2)'
    System::Call '*$1(i .r2, i .r3, i .r4, i .r5)'
    System::Free $1
    System::Call 'user32::LoadImage(p 0, t "$PLUGINSDIR\sh-cabecalho.bmp", i 0, i 0, i 0, i 0x10) p .r0'
    SendMessage $mui.Header.Image 0x0172 0 $0
    ; Largura e altura da imagem na escala: 34×41 a 100%.
    IntOp $0 34 * $6
    IntOp $0 $0 / 100
    IntOp $1 41 * $6
    IntOp $1 $1 / 100
    ; x = direita da faixa - imagem - 20 de margem; y = meio da faixa.
    IntOp $4 $4 - $0
    IntOp $6 20 * $6
    IntOp $6 $6 / 100
    IntOp $4 $4 - $6
    IntOp $5 $5 - $3
    IntOp $5 $5 - $1
    IntOp $5 $5 / 2
    IntOp $5 $5 + $3
    !insertmacro shPosicionar $mui.Header.Image $4 $5 $0 $1
    Pop $6
    Pop $5
    Pop $4
    Pop $3
    Pop $2
    Pop $1
    Pop $0
  FunctionEnd
!macroend

; As funções usam as variáveis do MUI: entram no customHeader, que vem depois dele.
!ifndef BUILD_UNINSTALLER
  !define MUI_CUSTOMFUNCTION_GUIINIT shCabecalho
!else
  !define MUI_CUSTOMFUNCTION_UNGUIINIT un.shCabecalho
!endif
!macro customHeader
  !ifndef BUILD_UNINSTALLER
    !insertmacro shCabecalho ""
  !else
    !insertmacro shCabecalho "un."
  !endif
!macroend

; A tela final, no lugar da do electron-builder: o painel petróleo com a logo e a frase à
; esquerda e, à direita, "Pronto!" em letra grande, o texto e "Abrir o SindiHoje agora".
!macro customFinishPage
  Function StartApp
    ${if} ${isUpdated}
      StrCpy $1 "--updated"
    ${else}
      StrCpy $1 ""
    ${endif}
    ${StdUtils.ExecShellAsUser} $0 "$launchLink" "open" "$1"
  FunctionEnd

  !define MUI_FINISHPAGE_RUN
  !define MUI_FINISHPAGE_RUN_FUNCTION "StartApp"
  !define MUI_FINISHPAGE_RUN_TEXT "Abrir o SindiHoje agora"
  !define MUI_PAGE_CUSTOMFUNCTION_SHOW shFinalMostrar
  !insertmacro MUI_PAGE_FINISH

  ; Depois da página: as variáveis $mui.FinishPage… nascem com ela.
  Function shFinalMostrar
    ; $6 escala, $7 largura e $8 altura da página, $9 largura do painel, $R0 margem.
    !insertmacro shEscala $6
    System::Call '*(i,i,i,i) p .r1'
    System::Call 'user32::GetClientRect(p $mui.FinishPage , p r1)'
    System::Call '*$1(i, i, i .r7, i .r8)'
    System::Free $1
    IntOp $9 $7 * 38
    IntOp $9 $9 / 100
    IntOp $R0 28 * $6
    IntOp $R0 $R0 / 100

    ShowWindow $mui.FinishPage.Image ${SW_HIDE}
    ShowWindow $mui.FinishPage.Title ${SW_HIDE}
    ShowWindow $mui.FinishPage.Text ${SW_HIDE}

    ; Os controles criados antes ficam por cima: a logo e a frase vêm antes do painel.
    !insertmacro shExtrair logo $6 "$PLUGINSDIR\sh-logo.bmp"
    ; 180×150 a 100%, como em build-instalador-windows.mjs.
    IntOp $R9 180 * $6
    IntOp $R9 $R9 / 100
    IntOp $R1 150 * $6
    IntOp $R1 $R1 / 100
    ${NSD_CreateBitmap} 0 0 $R9 $R1 ""
    Pop $R2
    ; No tamanho da própria imagem: o controle esticaria a imagem se mudasse de tamanho.
    ${NSD_SetImage} $R2 "$PLUGINSDIR\sh-logo.bmp" $R3

    ; A frase, embaixo no painel: duas linhas em branco e "em dia." no verde claro da logo.
    IntOp $R4 $9 - $R0
    IntOp $R4 $R4 - $R0
    IntOp $R5 30 * $6
    IntOp $R5 $R5 / 100
    CreateFont $R6 "Segoe UI Semibold" 16 600
    IntOp $R7 $8 - $R0
    IntOp $R7 $R7 - $R5
    ${NSD_CreateLabel} $R0 $R7 $R4 $R5 "em dia."
    Pop $R8
    SetCtlColors $R8 "4FC7B9" "0B4A5E"
    SendMessage $R8 ${WM_SETFONT} $R6 0
    IntOp $R5 $R5 * 2
    IntOp $R7 $R7 - $R5
    ${NSD_CreateLabel} $R0 $R7 $R4 $R5 "Sua agenda$\r$\nde síndico,"
    Pop $R8
    SetCtlColors $R8 "FFFFFF" "0B4A5E"
    SendMessage $R8 ${WM_SETFONT} $R6 0

    ; O painel petróleo, por baixo de tudo. Sem WS_EX_TRANSPARENT (o padrão dos rótulos),
    ; senão ele é pintado por último e cobre a frase.
    nsDialogs::CreateControl STATIC ${DEFAULT_STYLES} 0 0 0 $9 $8 ""
    Pop $R8
    SetCtlColors $R8 "FFFFFF" "0B4A5E"

    ; À direita: x = painel + 36, largura até 32 da borda.
    IntOp $R1 36 * $6
    IntOp $R1 $R1 / 100
    IntOp $R1 $R1 + $9
    IntOp $R4 $7 - $R1
    IntOp $R2 32 * $6
    IntOp $R2 $R2 / 100
    IntOp $R4 $R4 - $R2

    IntOp $R5 40 * $6
    IntOp $R5 $R5 / 100
    IntOp $R7 48 * $6
    IntOp $R7 $R7 / 100
    ${NSD_CreateLabel} $R1 $R5 $R4 $R7 "Pronto!"
    Pop $R8
    SetCtlColors $R8 "1C2726" "F8FBFA"
    CreateFont $R6 "Segoe UI Semibold" 24 600
    SendMessage $R8 ${WM_SETFONT} $R6 0

    IntOp $R5 $R5 + $R7
    IntOp $R5 $R5 + $R2
    IntOp $R7 $8 - $R5
    ${NSD_CreateLabel} $R1 $R5 $R4 $R7 "O SindiHoje já está no seu computador, na área de trabalho e no menu Iniciar.$\r$\n$\r$\nAs versões novas chegam sozinhas, sem precisar instalar de novo."
    Pop $R8
    SetCtlColors $R8 "34413F" "F8FBFA"
    CreateFont $R6 "Segoe UI" 12 400
    SendMessage $R8 ${WM_SETFONT} $R6 0

    ; "Abrir o SindiHoje agora", marcada, no pé da página.
    IntOp $R5 36 * $6
    IntOp $R5 $R5 / 100
    IntOp $R7 $8 - $R0
    IntOp $R7 $R7 - $R5
    !insertmacro shPosicionar $mui.FinishPage.Run $R1 $R7 $R4 $R5
    SendMessage $mui.FinishPage.Run ${WM_SETFONT} $R6 0
    ${NSD_Check} $mui.FinishPage.Run
  FunctionEnd
!macroend
