*&---------------------------------------------------------------------*
*& Include           ZKC_ODEV7_F01
*& Alt rutinler: HTTP çekme, XML parse, log kayıt
*&---------------------------------------------------------------------*


*& TCMB'den belirtilen tarihe ait XML'i HTTP GET ile çeker
FORM fetch_xml_from_tcmb USING    iv_datum       TYPE dats
                         CHANGING cv_xml_string  TYPE string
                                  cv_xml_xstring TYPE xstring
                                  cv_success     TYPE abap_bool.

  DATA: lv_url         TYPE string,
        lv_yyyy        TYPE char4,
        lv_mm          TYPE char2,
        lv_dd          TYPE char2,
        lv_yyyymm      TYPE char6,
        lv_ddmmyyyy    TYPE char8,
        lo_http_client TYPE REF TO if_http_client,
        lv_reason      TYPE string,
        lv_msg_tmp     TYPE char50.

  cv_success = abap_false.
  CLEAR: cv_xml_string, cv_xml_xstring.

  " Tarihten URL parçalarını oluştur (YYYYMMDD → YYYYMM klasörü + DDMMYYYY dosyası)
  lv_yyyy = iv_datum(4).
  lv_mm   = iv_datum+4(2).
  lv_dd   = iv_datum+6(2).
  CONCATENATE lv_yyyy lv_mm INTO lv_yyyymm.
  CONCATENATE lv_dd lv_mm lv_yyyy INTO lv_ddmmyyyy.
  CONCATENATE gc_tcmb_url_base lv_yyyymm '/' lv_ddmmyyyy '.xml' INTO lv_url.

  " HTTP istemcisi oluştur
  cl_http_client=>create_by_url(
    EXPORTING url    = lv_url
              ssl_id = gc_ssl_id
    IMPORTING client = lo_http_client
    EXCEPTIONS OTHERS = 4 ).
  IF sy-subrc <> 0.
    DATA(lv_err_client) = |HTTP istemcisi oluşturulamadı! Hata: { sy-subrc }|.
    MESSAGE lv_err_client TYPE 'I'.
    RETURN.
  ENDIF.

  " GET isteği gönder
  lo_http_client->request->set_header_field( name = '~request_method' value = 'GET' ).

  lo_http_client->send( EXCEPTIONS OTHERS = 4 ).
  IF sy-subrc <> 0.
    lo_http_client->get_last_error( IMPORTING message = lv_reason ).
    lv_msg_tmp = lv_reason.
    DATA(lv_err_conn) = |TCMB bağlantı hatası: { lv_msg_tmp }|.
    MESSAGE lv_err_conn TYPE 'I'.
    lo_http_client->close( ).
    RETURN.
  ENDIF.

  " Yanıtı al
  lo_http_client->receive( EXCEPTIONS OTHERS = 4 ).
  IF sy-subrc <> 0.
    lo_http_client->get_last_error( IMPORTING message = lv_reason ).
    lv_msg_tmp = lv_reason.
    DATA(lv_err_resp) = |HTTP yanıt hatası: { lv_msg_tmp }|.
    MESSAGE lv_err_resp TYPE 'I'.
    lo_http_client->close( ).
    RETURN.
  ENDIF.

  " HTTP durum kodunu kontrol et
  lo_http_client->response->get_status( IMPORTING code = DATA(lv_status_code) reason = DATA(lv_status_reason) ).
  IF lv_status_code <> 200.
    DATA(lv_code_str) = |{ lv_status_code }|.
    lv_msg_tmp = lv_status_reason.
    DATA(lv_err_http) = |TCMB HTTP Kodu: { lv_code_str } { lv_msg_tmp }|.
    MESSAGE lv_err_http TYPE 'I'.
    lo_http_client->close( ).
    RETURN.
  ENDIF.

  " Yanıtı string ve xstring olarak al
  cv_xml_string  = lo_http_client->response->get_cdata( ).
  cv_xml_xstring = lo_http_client->response->get_data( ).

  " xstring boşsa string'den dönüştür
  IF cv_xml_xstring IS INITIAL AND cv_xml_string IS NOT INITIAL.
    DATA(lo_conv) = cl_abap_conv_out_ce=>create( encoding = 'UTF-8' ).
    lo_conv->convert( EXPORTING data = cv_xml_string IMPORTING buffer = cv_xml_xstring ).
  ENDIF.

  lo_http_client->close( ).
  cv_success = abap_true.

ENDFORM.


*& XML'in XSTRING halini ZTCMB_LOG tablosuna kaydeder (MODIFY — varsa günceller)
FORM save_xml_to_log USING iv_datum      TYPE dats
                           iv_xml_xstring TYPE xstring.

  DATA: ls_log TYPE ztcmb_log.

  ls_log-mandt    = sy-mandt.
  ls_log-datum    = iv_datum.
  ls_log-xml_data = iv_xml_xstring.
  ls_log-erdat    = sy-datum.
  ls_log-erzet    = sy-uzeit.
  ls_log-ernam    = sy-uname.

  MODIFY ztcmb_log FROM ls_log.
  IF sy-subrc = 0.
    COMMIT WORK.
    DATA(lv_msg_log) = |XML verisi log tablosuna kaydedildi. Tarih: { iv_datum }|.
    MESSAGE lv_msg_log TYPE 'S'.
  ELSE.
    MESSAGE 'XML log kaydı başarısız oldu!' TYPE 'W'.
  ENDIF.

ENDFORM.


*& TCMB XML'ini iXML (CL_IXML) ile parse edip internal tabloya doldurur
FORM parse_xml_data USING    iv_xml_string TYPE string
                    CHANGING ct_rates      TYPE tt_rates
                             cv_success    TYPE abap_bool.

  DATA: lo_ixml        TYPE REF TO if_ixml,
        lo_sf          TYPE REF TO if_ixml_stream_factory,
        lo_istream     TYPE REF TO if_ixml_istream,
        lo_document    TYPE REF TO if_ixml_document,
        lo_parser      TYPE REF TO if_ixml_parser,
        lo_node_list   TYPE REF TO if_ixml_node_collection,
        lo_currency    TYPE REF TO if_ixml_node,
        lo_child       TYPE REF TO if_ixml_node,
        lo_children    TYPE REF TO if_ixml_node_list,
        lo_attr_map    TYPE REF TO if_ixml_named_node_map,
        lo_attr        TYPE REF TO if_ixml_node,
        lv_name        TYPE string,
        lv_value       TYPE string,
        ls_rate        TYPE ty_rate,
        lv_index       TYPE i,
        lv_count       TYPE i,
        lv_child_count TYPE i.

  cv_success = abap_false.
  CLEAR ct_rates.

  IF iv_xml_string IS INITIAL.
    RETURN.
  ENDIF.

  " iXML nesnelerini oluştur ve parse et
  lo_ixml     = cl_ixml=>create( ).
  lo_sf       = lo_ixml->create_stream_factory( ).
  lo_istream  = lo_sf->create_istream_string( iv_xml_string ).
  lo_document = lo_ixml->create_document( ).
  lo_parser   = lo_ixml->create_parser( stream_factory = lo_sf istream = lo_istream document = lo_document ).

  IF lo_parser->parse( ) <> 0.
    MESSAGE 'XML parse hatası oluştu!' TYPE 'I'.
    RETURN.
  ENDIF.

  " Tüm <Currency> elementlerini bul
  lo_node_list = lo_document->get_elements_by_tag_name( name = 'Currency' ).
  IF lo_node_list IS INITIAL.
    MESSAGE 'XML içinde Currency elementi bulunamadı!' TYPE 'I'.
    RETURN.
  ENDIF.

  lv_count = lo_node_list->get_length( ).
  IF lv_count = 0.
    RETURN.
  ENDIF.

  " Her Currency elementi için kur verilerini çıkar
  DO lv_count TIMES.
    lv_index = sy-index - 1.
    lo_currency = lo_node_list->get_item( lv_index ).
    CHECK lo_currency IS NOT INITIAL.
    CLEAR ls_rate.
    ls_rate-tcurr = gc_target_curr.

    " CurrencyCode attribute'ünden döviz kodunu al
    lo_attr_map = lo_currency->get_attributes( ).
    IF lo_attr_map IS NOT INITIAL.
      lo_attr = lo_attr_map->get_named_item( 'CurrencyCode' ).
      IF lo_attr IS NOT INITIAL.
        ls_rate-fcurr = lo_attr->get_value( ).
      ELSE.
        lo_attr = lo_attr_map->get_named_item( 'Kod' ).
        IF lo_attr IS NOT INITIAL.
          ls_rate-fcurr = lo_attr->get_value( ).
        ENDIF.
      ENDIF.
    ENDIF.

    " Alt elementleri (Isim, ForexBuying vs.) oku
    lo_children = lo_currency->get_children( ).
    IF lo_children IS NOT INITIAL.
      lv_child_count = lo_children->get_length( ).
      DO lv_child_count TIMES.
        lo_child = lo_children->get_item( sy-index - 1 ).
        CHECK lo_child IS NOT INITIAL.
        CHECK lo_child->get_type( ) = if_ixml_node=>co_node_element.
        lv_name  = lo_child->get_name( ).
        lv_value = lo_child->get_value( ).

        CASE lv_name.
          WHEN 'Isim'.
            ls_rate-currency_nm = lv_value.
          WHEN 'ForexBuying'.
            IF lv_value IS NOT INITIAL.
              PERFORM safe_string_to_curr USING lv_value CHANGING ls_rate-buying.
            ENDIF.
          WHEN 'ForexSelling'.
            IF lv_value IS NOT INITIAL.
              PERFORM safe_string_to_curr USING lv_value CHANGING ls_rate-selling.
            ENDIF.
          WHEN 'BanknoteBuying'.
            IF lv_value IS NOT INITIAL.
              PERFORM safe_string_to_curr USING lv_value CHANGING ls_rate-eff_buying.
            ENDIF.
          WHEN 'BanknoteSelling'.
            IF lv_value IS NOT INITIAL.
              PERFORM safe_string_to_curr USING lv_value CHANGING ls_rate-eff_selling.
            ENDIF.
        ENDCASE.
      ENDDO.
    ENDIF.

    APPEND ls_rate TO ct_rates.
  ENDDO.

  cv_success = abap_true.

ENDFORM.


*& XML string kur değerini CURR tipine güvenli dönüştürür
FORM safe_string_to_curr USING    iv_string TYPE string
                         CHANGING cv_curr   TYPE tcurr-ukurs.

  DATA: lv_temp TYPE string.
  lv_temp = iv_string.
  CONDENSE lv_temp NO-GAPS.

  TRY.
      cv_curr = lv_temp.
    CATCH cx_sy_conversion_no_number.
      CLEAR cv_curr.
  ENDTRY.

ENDFORM.
