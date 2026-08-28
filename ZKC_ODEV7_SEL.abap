*&---------------------------------------------------------------------*
*& Include           ZKC_ODEV7_SEL
*& Seçim ekranı tanımları
*&---------------------------------------------------------------------*

TABLES sscrfields.

SELECTION-SCREEN FUNCTION KEY 1.

SELECTION-SCREEN BEGIN OF BLOCK b01 WITH FRAME TITLE TEXT-b01.
  PARAMETERS: p_datum TYPE dats OBLIGATORY DEFAULT sy-datum - 1.
SELECTION-SCREEN END OF BLOCK b01.
