*&---------------------------------------------------------------------*
*& Include           ZKC_ODEV7_TOP
*& Global tip tanımları, sabitler ve değişkenler
*&---------------------------------------------------------------------*

" Sabitler
CONSTANTS:
  gc_tcmb_url_base TYPE string VALUE 'https://www.tcmb.gov.tr/kurlar/',
  gc_target_curr   TYPE tcurr-tcurr VALUE 'TRY',
  gc_ssl_id        TYPE ssfapplssl VALUE 'ANONYM',
  gc_mail_subject  TYPE so_obj_des VALUE 'TCMB Kurları Hk.',
  gc_sender_email  TYPE ad_smtpadr VALUE 'kaancoskun5038@gmail.com'.

" Döviz kuru satır tipi — ALV alanları
TYPES:
  BEGIN OF ty_rate,
    datum       TYPE dats,
    fcurr       TYPE tcurr-fcurr,
    currency_nm TYPE char50,
    tcurr       TYPE tcurr-tcurr,
    buying      TYPE tcurr-ukurs,
    selling     TYPE tcurr-ukurs,
    eff_buying  TYPE tcurr-ukurs,
    eff_selling TYPE tcurr-ukurs,
  END OF ty_rate,
  tt_rates TYPE STANDARD TABLE OF ty_rate WITH DEFAULT KEY,

  BEGIN OF ty_mail_recipient,
    uname        TYPE char12,
    send_mail    TYPE char1,
    smtp_addr_to TYPE ad_smtpadr,
    smtp_addr_cc TYPE ad_smtpadr,
  END OF ty_mail_recipient,
  tt_mail_recipients TYPE STANDARD TABLE OF ty_mail_recipient WITH DEFAULT KEY.

" Global değişkenler
DATA:
  gv_xml_string  TYPE string,
  gv_xml_xstring TYPE xstring,
  gt_rates       TYPE tt_rates,
  gv_fetch_ok    TYPE abap_bool,
  gv_parse_ok    TYPE abap_bool.

" ALV Event Handler Sınıfı (Tanımlama)
CLASS lcl_events DEFINITION.
  PUBLIC SECTION.
    METHODS: on_added_function FOR EVENT added_function OF cl_salv_events_table
               IMPORTING e_salv_function.
ENDCLASS.
