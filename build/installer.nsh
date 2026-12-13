; Identidade do SindiHoje no instalador. O electron-builder inclui este arquivo antes das telas.
; As imagens (installerSidebar.bmp e installerHeader.bmp) saem de scripts/build-instalador-windows.mjs,
; no repositório SindiHoje; o fundo delas é a mesma cor de MUI_BGCOLOR.

; A letra do Windows em vez da antiga do NSIS.
SetFont "Segoe UI" 9

; Fundo claro e texto em grafite, como no app (#F8FBFA e #1C2726).
!define MUI_BGCOLOR "F8FBFA"
!define MUI_TEXTCOLOR "1C2726"

!ifndef BUILD_UNINSTALLER
  !define MUI_FINISHPAGE_TITLE "Pronto! O SindiHoje já está no seu computador."
  !define MUI_FINISHPAGE_TEXT "Ele fica na área de trabalho e no menu Iniciar. As versões novas chegam sozinhas, sem precisar instalar de novo."
  !define MUI_FINISHPAGE_RUN_TEXT "Abrir o SindiHoje agora"
!endif
