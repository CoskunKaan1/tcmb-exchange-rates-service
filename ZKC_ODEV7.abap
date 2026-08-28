*&---------------------------------------------------------------------*
*& Report ZKC_ODEV7
*& TCMB Döviz Kuru Raporu — XML çekme, ALV gösterim, PDF mail gönderimi
*&---------------------------------------------------------------------*
REPORT zkc_odev7.

INCLUDE zkc_odev7_top.  " Global tipler, sabitler, değişkenler
INCLUDE zkc_odev7_sel.  " Seçim ekranı


INITIALIZATION.
  " TEXT-B01 = 'Tarih Seçimi' (SE38 > Text Elements'te tanımlanmalı)
  
  " Buton ayarları
  DATA: ls_functxt TYPE smp_dyntxt.
  ls_functxt-icon_id   = icon_configuration.
  ls_functxt-icon_text = 'Mail Ayarları'.
  ls_functxt-quickinfo = 'Mail Alıcılarını Düzenle'.
  sscrfields-functxt_01 = ls_functxt.


AT SELECTION-SCREEN.
  " Seçim ekranındaki "Mail Ayarları" butonuna basıldıysa SM30'u aç
  IF sscrfields-ucomm = 'FC01'.
    CALL FUNCTION 'VIEW_MAINTENANCE_CALL'
      EXPORTING
        action      = 'U'
        view_name   = 'ZTCMB_MAIL_CFG_V'.
  ENDIF.

  " Tarih bugünden küçük olmalı
  IF p_datum >= sy-datum.
    MESSAGE 'Tarih bugünden küçük olmalıdır! Lütfen geçmiş bir tarih giriniz.' TYPE 'E'.
  ENDIF.


START-OF-SELECTION.

  " TCMB'den XML çek
  PERFORM fetch_xml_from_tcmb USING    p_datum
                              CHANGING gv_xml_string
                                       gv_xml_xstring
                                       gv_fetch_ok.

  IF gv_fetch_ok = abap_false.
    MESSAGE 'TCMB web sitesinden veri alınamadı!' TYPE 'E'.
  ENDIF.

  " XML'i log tablosuna kaydet
  PERFORM save_xml_to_log USING p_datum gv_xml_xstring.

  " XML'i parse et
  PERFORM parse_xml_data USING    gv_xml_string
                         CHANGING gt_rates
                                  gv_parse_ok.

  IF gv_parse_ok = abap_false.
    MESSAGE 'XML verisi ayrıştırılamadı!' TYPE 'E'.
  ENDIF.

  IF gt_rates IS INITIAL.
    MESSAGE 'Girilen tarih için kur verisi bulunamadı.' TYPE 'W'.
  ENDIF.

  " Tarih ve hedef para birimi alanlarını doldur
  LOOP AT gt_rates ASSIGNING FIELD-SYMBOL(<fs_rate>).
    <fs_rate>-datum = p_datum.
    <fs_rate>-tcurr = gc_target_curr.
  ENDLOOP.


END-OF-SELECTION.

  " ALV göster (Mail gönderimi ALV içindeki özel butona bağlandı)
  PERFORM display_alv USING gt_rates.

INCLUDE zkc_odev7_f01.  " HTTP çekme, XML parse, log kayıt
INCLUDE zkc_odev7_f02.  " ALV, PDF üretimi, mail gönderimi
