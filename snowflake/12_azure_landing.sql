/* v2.0 Azure landing: external stages on ADLS + auto-ingest pipe (Event Grid -> queue).
   Replaces the internal stages from 02 and the REFRESH-based pipe from 06.
   Needs: S2C_AZURE_INT (storage) + S2C_AZURE_NOTIF_INT (queue) created once as ACCOUNTADMIN,
   with USAGE granted to S2C_ADMIN. Run: python scripts/run_sql.py --db <DB> snowflake/12_azure_landing.sql */
USE ROLE S2C_ADMIN;
USE WAREHOUSE S2C_WH;

CREATE OR REPLACE STAGE S2C_DEV.RAW.STG_BATCH
  URL = 'azure://sts2cdev.blob.core.windows.net/landing/batch/'
  STORAGE_INTEGRATION = S2C_AZURE_INT
  DIRECTORY = (ENABLE = TRUE)
  COMMENT = 'Batch files in ADLS landing/batch (loaded by Airflow)';

CREATE OR REPLACE STAGE S2C_DEV.RAW.STG_STREAM
  URL = 'azure://sts2cdev.blob.core.windows.net/landing/stream/'
  STORAGE_INTEGRATION = S2C_AZURE_INT
  DIRECTORY = (ENABLE = TRUE)
  COMMENT = 'Stream files in ADLS landing/stream (Snowpipe auto-ingest)';

CREATE OR REPLACE PIPE S2C_DEV.RAW.PIPE_RISK_EVENTS
  AUTO_INGEST = TRUE
  INTEGRATION = 'S2C_AZURE_NOTIF_INT'
  COMMENT = 'Auto-ingest risk events from ADLS landing/stream (Event Grid -> queue)'
AS
COPY INTO S2C_DEV.RAW.RISK_EVENTS (RAW, _FILE_NAME, _FILE_ROW_NUMBER, _FILE_CONTENT_KEY, _FILE_LAST_MODIFIED, _LOADED_AT)
FROM (
    SELECT $1, METADATA$FILENAME, METADATA$FILE_ROW_NUMBER, METADATA$FILE_CONTENT_KEY,
           METADATA$FILE_LAST_MODIFIED, METADATA$START_SCAN_TIME
    FROM @S2C_DEV.RAW.STG_STREAM/risk_events/
)
FILE_FORMAT = (FORMAT_NAME = 'S2C_DEV.RAW.FF_JSON')
ON_ERROR = CONTINUE;
