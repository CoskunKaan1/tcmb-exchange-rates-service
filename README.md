# TCMB Exchange Rates Service (SAP ABAP HTTP, iXML, SALV & BCS)

An SAP ABAP integration report (`ZKC_ODEV7`) that fetches historical daily exchange rates from the Central Bank of the Republic of Türkiye (**TCMB / CBRT**) XML endpoint via HTTPS, logs raw XML payloads, parses currency data with `CL_IXML`, displays results in `CL_SALV_TABLE`, and emails `.XLS` reports via SAP Business Communication Services (`CL_BCS`).

## Features

- **Selection Screen & Mail Configuration (`ZKC_ODEV7_SEL`)**:
  - Date parameter (`P_DATUM`, defaults to `sy-datum - 1`, validated to be strictly before today).
  - Application toolbar button (`FC01` — "Mail Ayarları") opens `SM30` maintenance view `ZTCMB_MAIL_CFG_V` via `VIEW_MAINTENANCE_CALL`.
- **HTTPS Fetch & Raw XML Archiving (`ZKC_ODEV7_F01`)**:
  - Builds historical TCMB URL `https://www.tcmb.gov.tr/kurlar/YYYYMM/DDMMYYYY.xml`.
  - Executes HTTP `GET` via `CL_HTTP_CLIENT=>CREATE_BY_URL` (`ssl_id = 'ANONYM'`), checks HTTP `200`, and stores the raw `XSTRING` XML response in custom log table `ZTCMB_LOG`.
- **DOM XML Parsing (`CL_IXML`)**: Parses `<Currency>` nodes to extract `CurrencyCode`/`Kod`, `Isim`, `ForexBuying`, `ForexSelling`, `BanknoteBuying`, and `BanknoteSelling` against `TRY`.
- **SALV Grid & Automated Email Dispatch (`ZKC_ODEV7_F02`)**:
  - Renders parsed rates in `CL_SALV_TABLE` with zebra striping, optimized columns, and a custom `SEND_MAIL` toolbar button (`LCL_EVENTS`).
  - Generates a UTF-8 HTML table with BOM (`TCMB_Doviz_Kurlari.xls`) and sends it via `CL_BCS` / `CL_DOCUMENT_BCS` / `CL_CAM_ADDRESS_BCS` to active TO and CC recipients configured in `ZTCMB_MAIL_CFG`.

## Repository Contents

| File | Description |
| :--- | :--- |
| `ZKC_ODEV7.abap` | Main executable report |
| `ZKC_ODEV7_TOP.abap` | Constants, types, globals, and `LCL_EVENTS` definition |
| `ZKC_ODEV7_SEL.abap` | Selection screen & mail-settings toolbar trigger |
| `ZKC_ODEV7_F01.abap` | `CL_HTTP_CLIENT` request, `ZTCMB_LOG` persistence, `CL_IXML` parsing |
| `ZKC_ODEV7_F02.abap` | `CL_SALV_TABLE` output, XLS generation, and `CL_BCS` email dispatch |

## Prerequisites & SAP Setup

1. **SSL Certificate (`STRUST`)**: Import the TCMB root/intermediate SSL certificate under `SSL Client (Anonymous)` (`ANONYM`).
2. **SMTP (`SCOT`)**: Ensure outbound mail is configured for `CL_BCS`.
3. **Custom DDIC (`SE11` / `SE54`)**: Create `ZTCMB_LOG`, `ZTCMB_MAIL_CFG`, and maintenance view `ZTCMB_MAIL_CFG_V`.
4. **GUI Status (`SE41`)**: Copy `SALV_TABLE_STANDARD` to `STANDARD` on program `ZKC_ODEV7` and add custom function code `SEND_MAIL`.
5. Activate all includes in `SE80`/`SE38` and execute (`F8`).
