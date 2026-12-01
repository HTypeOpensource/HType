@echo off
rem Baut das deutsche Woerterbuch aus echten Daten (Leipzig Corpora Collection) und legt es in den Projektordner.
rem Aufruf: Doppelklick oder in der Eingabeaufforderung im Projektordner: tools\woerterbuch-bauen.cmd
rem Braucht Node.js (ab Version 18) und eine Internetverbindung. Dauer: einige Minuten, Arbeitsspeicher bis 4 GB.
cd /d "%~dp0\.."
echo ACHTUNG: Seit Teil 27 enthaelt das Projekt fertige, bessere Woerterbuecher (Deutsch, Englisch, Arabisch).
echo Dieses Skript ist der aeltere Weg (Leipzig-Korpora, ohne Dreiwort-Block) und ersetzt dict_de.tdb durch eine einfachere Datei.
set /p WEITER=Trotzdem fortfahren? (j/N): 
if /i not "%WEITER%"=="j" exit /b 0
node --version >nul 2>&1
if errorlevel 1 (
  echo Node.js fehlt. Bitte von https://nodejs.org die LTS-Version installieren und das Skript noch einmal starten.
  pause
  exit /b 1
)
node --max-old-space-size=4096 tools\fetch_corpus.mjs --lang de --build
if errorlevel 1 (
  echo Das Bauen ist fehlgeschlagen. Meldung oben lesen oder an Claude schicken.
  pause
  exit /b 1
)
echo.
echo Fertig: entry\src\main\resources\rawfile\dict_de.tdb ist neu. Jetzt die App in DevEco Studio neu bauen und installieren.
echo Hinweis: Beim naechsten Projekt-ZIP die mitgelieferten .tdb-Dateien wieder uebernehmen, sie sind besser.
pause
