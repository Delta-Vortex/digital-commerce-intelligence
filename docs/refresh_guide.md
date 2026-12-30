# Refresh guide

## 1. Install

1. Open the [BigQuery console](https://console.cloud.google.com/bigquery), sign in and create a project. Do not add billing.
2. Install the [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) and Python 3.11 or later.
3. Run the setup with your project ID:

```
powershell -ExecutionPolicy Bypass -File scripts\setup_windows.ps1 -Project "<your project ID>"
```

It installs the packages, opens the Google sign-in and tests the connection. Tick the permission for Google Cloud data. The Cloud SQL permission is not needed.

**Credentials:** Google's own tool stores the sign-in in your Windows profile, outside this project. The project has no key files. The project ID is saved in `local/`, which Git ignores.

## 2. Build, validate and test

```
.venv\Scripts\python scripts\run_all.py
```

This builds the tables, exports them to `data/export`, runs the independent validation and all tests. It takes about six minutes and ends with **ALL STEPS FINISHED**.

Another period:

```
.venv\Scripts\python scripts\pipeline.py --start 2020-12-01 --end 2020-12-31
```

The validation and the texts in the report belong to the full period, so run the full build before using them again.

## 3. Power BI

```
.venv\Scripts\python scripts\open_report.py
```

This makes a copy in `local/powerbi` that points to `data/export` on your computer, and opens it. Choose **Refresh now**. If the first refresh stops with "A cyclic reference was encountered", close the message and refresh again.

You can also open `powerbi\DigitalCommerce.pbip` directly and set the folder under **Transform data > Edit parameters > ExportFolder**. Do not commit that change: it holds a folder name from your computer.

## 4. Reconciliation

1. In Power BI, open the **DAX query view**, choose **Run**, then **Copy > Entire table**.
2. Save the clipboard and compare:

```
Get-Clipboard -Raw | Set-Content -Encoding utf8 -NoNewline local\powerbi_export.tsv
.venv\Scripts\python scripts\reconcile.py
```

It ends with **ALL FIGURES MATCH**.

## Common problems

| Problem | Solution |
|---|---|
| "No Google Cloud project" | Run the setup script again, or set `GOOGLE_CLOUD_PROJECT` |
| "Reauthentication is needed" | Run `gcloud auth application-default login` |
| "Table not found" | Sandbox tables expire after 60 days. Run `run_all.py` again |
| "Query exceeded limit for bytes billed" | A query would read more than 10 GiB. Check the change before you raise the limit |
| Power BI cannot find a file | Run `open_report.py`, or correct `ExportFolder` |
| "An Application Control policy has blocked this file" | Windows blocked a package. The project does not need `pyarrow`, so do not install it |
