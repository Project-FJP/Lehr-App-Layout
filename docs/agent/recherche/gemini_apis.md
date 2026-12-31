# Gemini Notebook API und File Search

Aus der Google-Dokumentation, gelesen am 31.12.2026. Nicht mit echten Konten getestet.

## Notebook API (`https://notebook.googleapis.com/v1`)

Öffentliche Vorschau, Änderungen möglich. ([Übersicht](https://developers.google.com/notebook/docs), [Referenz](https://developers.google.com/notebook/reference/rest))

- **Methoden:** Notebooks anlegen, lesen, auflisten, umbenennen. Quellen anlegen, lesen, auflisten. **Kein Löschen, keine Fragen, kein Chat.**
- **Konten:** nur private Google-Konten. Workspace ergibt `403` mit `WORKSPACE_ACCOUNT_NOT_SUPPORTED`. Wer sich noch nie auf notebook.google.com angemeldet hat, bekommt `404`. ([Anmeldung](https://developers.google.com/notebook/docs/authentication))
- **Token:** OAuth 2.0 mit Scope `https://www.googleapis.com/auth/notebook`. API-Schlüssel gehen nicht.
- **`x-goog-user-project`:** laut Doku Pflicht bei Application Default Credentials. Für andere OAuth-Clients ist es nicht beschrieben. Unsere Spezifikation verlangt den Header immer.
- **Grenzen:** Quelle anlegen 20 pro Minute und Nutzer, 100 Schreibzugriffe pro Minute und Projekt. Im Gratis-Tarif 50 Quellen je Notebook. Text je Quelle höchstens 1 MB. Unsere 15 pro Minute und 40 Quellen passen. ([Limits](https://developers.google.com/notebook/docs/rate-limits))
- **Link zu einem einzelnen Notebook:** nicht dokumentiert. Nur `https://notebook.google.com` verlinken.

```text
POST /v1/notebooks                {"display_name": "Modultitel"}
  -> {"name": "notebooks/<uuid>", "displayName": "...", "createTime": "..."}
POST /v1/notebooks/<uuid>/sources {"display_name": "...", "mime_type": "text/markdown",
                                   "text_content": {"content": "..."}}
  -> state PROCESSING, dann GET /v1/<source name> bis ACTIVE oder FAILED
```

Anfragen zeigt die Doku in `snake_case`, Antworten in `camelCase`. Der Feldname für die nächste Seite einer Liste ist nicht dokumentiert.

## File Search (`https://generativelanguage.googleapis.com/v1beta`)

Liefert die Antworten mit Quellen für `S-06`. ([Doku](https://ai.google.dev/gemini-api/docs/file-search), [generateContent-Fassung](https://ai.google.dev/gemini-api/docs/generate-content/file-search))

- **Schlüssel:** Header `x-goog-api-key`. OAuth erwähnen die beiden Seiten nicht.
- **`generateContent` heißt in der Doku inzwischen „Legacy“.** Empfohlen ist die Interactions API.
- **Grenzen:** 100 MB je Dokument, 1 GB Speicher im Gratis-Tarif. Daten bleiben bis zum Löschen gespeichert.
- **Datenschutz offen:** Ob Google Inhalte im Gratis-Tarif weiterverwendet, steht nicht auf diesen Seiten. Vor der Freigabe an Nutzer klären.

```text
POST /v1beta/fileSearchStores      {"displayName": "..."}  -> name = fileSearchStores/<id>
POST /upload/v1beta/fileSearchStores/<id>:uploadToFileSearchStore
     X-Goog-Upload-Protocol: resumable, X-Goog-Upload-Command: start,
     X-Goog-Upload-Header-Content-Length, X-Goog-Upload-Header-Content-Type
     -> Header x-goog-upload-url; dorthin die Bytes mit
        X-Goog-Upload-Offset: 0, X-Goog-Upload-Command: upload, finalize
POST /v1beta/interactions          {"model": "gemini-3.8-flash", "input": "Frage",
     "tools": [{"type": "file_search", "file_search_store_names": ["fileSearchStores/<id>"]}]}
     -> steps[] mit type "model_output" -> content[] -> annotations[] (type "file_citation", file_name)
DELETE /v1beta/fileSearchStores/<id>/documents/<doc>?force=true
```

Als `displayName` die `chunk_id` senden. Die Zitate nennen den Dateinamen, so lässt sich der Verweis auf den eigenen Chunk zurückführen. Das ist aus der Doku abgeleitet und muss mit einem echten Aufruf bestätigt werden.
