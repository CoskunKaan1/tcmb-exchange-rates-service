*&---------------------------------------------------------------------*
*& Include           ZKC_ODEV7_F02
*& Alt rutinler: ALV gösterimi, PDF üretimi, mail gönderimi
*&---------------------------------------------------------------------*


*& CL_SALV_TABLE ile kur verilerini ALV Grid'de gösterir

" ALV Event Handler Sınıfı (Implementasyon)
CLASS lcl_events IMPLEMENTATION.
  METHOD on_added_function.
    IF e_salv_function = 'SEND_MAIL'.
      " Gönder butonuna basıldığında Excel oluştur ve mail at
      PERFORM generate_excel_and_send_mail USING gt_rates.
    ENDIF.
  ENDMETHOD.
ENDCLASS.

FORM display_alv USING it_rates TYPE tt_rates.

  DATA: lo_salv    TYPE REF TO cl_salv_table,
        lo_columns TYPE REF TO cl_salv_columns_table,
        lo_column  TYPE REF TO cl_salv_column,
        lo_display TYPE REF TO cl_salv_display_settings,
        lo_funcs   TYPE REF TO cl_salv_functions_list,
        lo_events  TYPE REF TO cl_salv_events_table,
        lo_event_handler TYPE REF TO lcl_events,
        lt_rates   TYPE tt_rates.

  lt_rates = it_rates.

  TRY.
      cl_salv_table=>factory( IMPORTING r_salv_table = lo_salv CHANGING t_table = lt_rates ).
    CATCH cx_salv_msg INTO DATA(lx_salv).
      DATA(lv_err_salv) = |ALV oluşturulamadı: { lx_salv->get_text( ) }|.
      MESSAGE lv_err_salv TYPE 'E'.
      RETURN.
  ENDTRY.

  " Standart ALV fonksiyonlarını aktifle ve özel GUI statüsünü ayarla
  lo_funcs = lo_salv->get_functions( ).
  lo_funcs->set_all( abap_true ).
  
  " DİKKAT: ZKC_ODEV7 programı için SE41'de 'STANDARD' isimli bir GUI Status kopyalanmalı
  " ve içine 'SEND_MAIL' fonksiyon kodlu bir buton eklenmelidir.
  lo_salv->set_screen_status(
    pfstatus      = 'STANDARD'
    report        = sy-repid
    set_functions = lo_salv->c_functions_all ).

  " Olay dinleyiciyi kaydet
  lo_events = lo_salv->get_event( ).
  CREATE OBJECT lo_event_handler.
  SET HANDLER lo_event_handler->on_added_function FOR lo_events.

  " Kolon başlıklarını ayarla
  lo_columns = lo_salv->get_columns( ).
  lo_columns->set_optimize( abap_true ).

  TRY.
      lo_column = lo_columns->get_column( 'DATUM' ).
      lo_column->set_short_text( 'Tarih' ).
      lo_column->set_medium_text( 'Tarih' ).
      lo_column->set_long_text( 'Tarih' ).

      lo_column = lo_columns->get_column( 'FCURR' ).
      lo_column->set_short_text( 'Dvz Kodu' ).
      lo_column->set_medium_text( 'Döviz Kodu' ).
      lo_column->set_long_text( 'Döviz Kodu' ).

      lo_column = lo_columns->get_column( 'CURRENCY_NM' ).
      lo_column->set_short_text( 'Tanım' ).
      lo_column->set_medium_text( 'Döviz Tanımı' ).
      lo_column->set_long_text( 'Döviz Tanımı' ).

      lo_column = lo_columns->get_column( 'TCURR' ).
      lo_column->set_short_text( 'Hedef PB' ).
      lo_column->set_medium_text( 'Hedef Para Birimi' ).
      lo_column->set_long_text( 'Hedef Para Birimi' ).

      lo_column = lo_columns->get_column( 'BUYING' ).
      lo_column->set_short_text( 'Alış' ).
      lo_column->set_medium_text( 'Alış Kuru' ).
      lo_column->set_long_text( 'Döviz Alış Kuru' ).

      lo_column = lo_columns->get_column( 'SELLING' ).
      lo_column->set_short_text( 'Satış' ).
      lo_column->set_medium_text( 'Satış Kuru' ).
      lo_column->set_long_text( 'Döviz Satış Kuru' ).

      lo_column = lo_columns->get_column( 'EFF_BUYING' ).
      lo_column->set_short_text( 'Ef.Alış' ).
      lo_column->set_medium_text( 'Efektif Alış' ).
      lo_column->set_long_text( 'Efektif Alış Kuru' ).

      lo_column = lo_columns->get_column( 'EFF_SELLING' ).
      lo_column->set_short_text( 'Ef.Satış' ).
      lo_column->set_medium_text( 'Efektif Satış' ).
      lo_column->set_long_text( 'Efektif Satış Kuru' ).
    CATCH cx_salv_not_found.
  ENDTRY.

  " Zebra deseni ve başlık
  lo_display = lo_salv->get_display_settings( ).
  lo_display->set_striped_pattern( abap_true ).
  lo_display->set_list_header( 'TCMB Döviz Kurları' ).

  lo_salv->display( ).

ENDFORM.


*& Excel oluştur ve mail gönder (ALV'den önce otomatik çağrılır)
FORM generate_excel_and_send_mail USING it_rates TYPE tt_rates.

  DATA: lv_excel_xstring TYPE xstring,
        lv_excel_ok      TYPE abap_bool.

  PERFORM generate_excel USING it_rates CHANGING lv_excel_xstring lv_excel_ok.

  IF lv_excel_ok = abap_true AND lv_excel_xstring IS NOT INITIAL.
    PERFORM send_mail_with_excel USING lv_excel_xstring.
  ELSE.
    MESSAGE 'Excel oluşturulamadığı için mail gönderilemedi.' TYPE 'I'.
  ENDIF.

ENDFORM.


*& Kur verilerini HTML Table formatında string'e çevirip Excel (XLS) için XSTRING üretir
FORM generate_excel USING    it_rates         TYPE tt_rates
                    CHANGING cv_excel_xstring TYPE xstring
                             cv_excel_ok      TYPE abap_bool.

  DATA: lv_string TYPE string,
        lv_date   TYPE char10,
        lv_bom    TYPE xstring.

  cv_excel_ok = abap_false.
  CLEAR cv_excel_xstring.

  " 1. Excel'in düzgün açabilmesi için HTML Tablo yapısı kuruyoruz
  " Meta charset utf-8 ile Türkçe karakter sorunu çözülür
  lv_string = '<html><head><meta charset="utf-8"></head><body>'.
  lv_string = lv_string && '<table border="1">'.
  
  " Başlık satırı
  lv_string = lv_string && '<tr>' &&
              '<th style="background-color:#D3D3D3;">Tarih</th>' &&
              '<th style="background-color:#D3D3D3;">Döviz Kodu</th>' &&
              '<th style="background-color:#D3D3D3;">Tanımı</th>' &&
              '<th style="background-color:#D3D3D3;">Hedef PB</th>' &&
              '<th style="background-color:#D3D3D3;">Alış Kuru</th>' &&
              '<th style="background-color:#D3D3D3;">Satış Kuru</th>' &&
              '<th style="background-color:#D3D3D3;">Efektif Alış</th>' &&
              '<th style="background-color:#D3D3D3;">Efektif Satış</th>' &&
              '</tr>'.

  " 2. Verileri HTML tablo satırlarına (TR/TD) ekleyelim
  LOOP AT it_rates INTO DATA(ls_rate).
    CONCATENATE ls_rate-datum+6(2) '.' ls_rate-datum+4(2) '.' ls_rate-datum(4) INTO lv_date.
    
    lv_string = lv_string && '<tr>' &&
                '<td>' && lv_date && '</td>' &&
                '<td>' && ls_rate-fcurr && '</td>' &&
                '<td>' && ls_rate-currency_nm && '</td>' &&
                '<td>' && ls_rate-tcurr && '</td>' &&
                '<td>' && |{ ls_rate-buying }| && '</td>' &&
                '<td>' && |{ ls_rate-selling }| && '</td>' &&
                '<td>' && |{ ls_rate-eff_buying }| && '</td>' &&
                '<td>' && |{ ls_rate-eff_selling }| && '</td>' &&
                '</tr>'.
  ENDLOOP.

  lv_string = lv_string && '</table></body></html>'.

  " 3. String verisini XSTRING'e çevirirken UTF-8 formatını (4110) zorla
  CALL FUNCTION 'SCMS_STRING_TO_XSTRING'
    EXPORTING
      text     = lv_string
      encoding = '4110' " UTF-8
    IMPORTING
      buffer   = cv_excel_xstring
    EXCEPTIONS
      OTHERS   = 1.

  IF sy-subrc = 0.
    " Excel'in UTF-8 olduğunu hemen anlaması için dosyanın başına BOM (Byte Order Mark) ekliyoruz
    lv_bom = cl_abap_char_utilities=>byte_order_mark_utf8.
    CONCATENATE lv_bom cv_excel_xstring INTO cv_excel_xstring IN BYTE MODE.
    
    cv_excel_ok = abap_true.
  ENDIF.

ENDFORM.


*& CL_BCS ile Excel ekli e-posta gönderir
FORM send_mail_with_excel USING iv_excel_xstring TYPE xstring.

  DATA: lo_send_request TYPE REF TO cl_bcs,
        lo_document     TYPE REF TO cl_document_bcs,
        lo_sender       TYPE REF TO if_sender_bcs,
        lo_recipient    TYPE REF TO if_recipient_bcs,
        lt_recipients   TYPE tt_mail_recipients,
        lt_body         TYPE bcsy_text,
        ls_body         TYPE soli,
        lt_att_hex      TYPE solix_tab,
        lv_att_size     TYPE sood-objlen,
        lv_sent         TYPE os_boolean.

  " Bakım tablosundan aktif alıcıları oku
  SELECT uname send_mail smtp_addr_to smtp_addr_cc INTO TABLE lt_recipients
    FROM ztcmb_mail_cfg WHERE send_mail = 'X'.

  IF lt_recipients IS INITIAL.
    MESSAGE 'Aktif mail alıcısı bulunamadı (ZTCMB_MAIL_CFG).' TYPE 'I'.
    RETURN.
  ENDIF.

  " En az bir tane TO (Ana Alıcı) adresi var mı kontrol et
  LOOP AT lt_recipients TRANSPORTING NO FIELDS WHERE smtp_addr_to IS NOT INITIAL.
    EXIT. " Bir tane bulmamız yeterli, döngüden çık
  ENDLOOP.
  IF sy-subrc <> 0.
    MESSAGE 'Ana alıcı (TO) mail adresi bulunamadı! Lütfen bakım tablosunu kontrol edin.' TYPE 'I'.
    RETURN.
  ENDIF.

  TRY.
      lo_send_request = cl_bcs=>create_persistent( ).

      " Mail gövdesi
      ls_body-line = 'Merhaba,'.                          APPEND ls_body TO lt_body.
      CLEAR ls_body.                                       APPEND ls_body TO lt_body.
      ls_body-line = 'TCMB kurları aşağıdaki gibidir.'.   APPEND ls_body TO lt_body.
      CLEAR ls_body.                                       APPEND ls_body TO lt_body.
      ls_body-line = 'Kurlar Excel (XLS) formatında ekte sunulmuştur.'. APPEND ls_body TO lt_body.
      CLEAR ls_body.                                       APPEND ls_body TO lt_body.
      ls_body-line = 'İyi çalışmalar.'.                   APPEND ls_body TO lt_body.

      lo_document = cl_document_bcs=>create_document( i_type = 'RAW' i_text = lt_body i_subject = gc_mail_subject ).

      " Excel'i ek olarak ekle
      IF iv_excel_xstring IS NOT INITIAL.
        lt_att_hex  = cl_document_bcs=>xstring_to_solix( iv_excel_xstring ).
        lv_att_size = xstrlen( iv_excel_xstring ).
        lo_document->add_attachment( i_attachment_type = 'XLS' i_attachment_subject = 'TCMB_Doviz_Kurlari'
                                     i_attachment_size = lv_att_size i_att_content_hex = lt_att_hex ).
      ENDIF.

      lo_send_request->set_document( lo_document ).

      " Gönderen
      lo_sender = cl_cam_address_bcs=>create_internet_address( gc_sender_email ).
      lo_send_request->set_sender( lo_sender ).

      " Alıcıları ekle
      LOOP AT lt_recipients INTO DATA(ls_recip).
        
        " Eğer Ana Alıcı (TO) mail adresi doluysa ekle
        IF ls_recip-smtp_addr_to IS NOT INITIAL.
          lo_recipient = cl_cam_address_bcs=>create_internet_address( ls_recip-smtp_addr_to ).
          lo_send_request->add_recipient( i_recipient = lo_recipient i_express = 'X' ).
        ENDIF.

        " Eğer Bilgi (CC) mail adresi doluysa ekle
        IF ls_recip-smtp_addr_cc IS NOT INITIAL.
          lo_recipient = cl_cam_address_bcs=>create_internet_address( ls_recip-smtp_addr_cc ).
          lo_send_request->add_recipient( i_recipient = lo_recipient i_express = 'X' i_copy = 'X' ).
        ENDIF.
        
      ENDLOOP.

      " Gönder
      lo_send_request->set_send_immediately( 'X' ).
      lv_sent = lo_send_request->send( ).

      IF lv_sent = abap_true.
        COMMIT WORK AND WAIT.
        DATA(lv_count_str) = |{ lines( lt_recipients ) }|.
        DATA(lv_msg_sent) = |Mail gönderildi. Alıcı sayısı: { lv_count_str }|.
        MESSAGE lv_msg_sent TYPE 'S'.
      ELSE.
        MESSAGE 'Mail gönderilemedi!' TYPE 'I'.
      ENDIF.

    CATCH cx_bcs INTO DATA(lx_bcs).
      DATA: lv_err_msg TYPE char50.
      lv_err_msg = lx_bcs->get_text( ).
      DATA(lv_msg_err) = |Mail gönderim hatası: { lv_err_msg }|.
      MESSAGE lv_msg_err TYPE 'I'.
  ENDTRY.

ENDFORM.
