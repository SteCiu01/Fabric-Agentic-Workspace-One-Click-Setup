@echo off
REM Runs every Pester test file in this folder, each in its own Windows PowerShell process.
REM Uses %~dp0 so the path works for any user / any clone location.
REM Exit code 0 only when no test failed; anything else: failed tests, or a run did not start.
setlocal

set "TESTS_DIR=%~dp0"
set "TESTS_EXIT=0"

echo Running Pester tests in "%TESTS_DIR%" (one PowerShell process per file)
echo.

for %%F in ("%TESTS_DIR%*.Tests.ps1") do call :run "%%~fF"

echo.
if "%TESTS_EXIT%"=="0" echo RESULT: PASSED - no test failed. Skipped and not-run tests are counted in the summary above.
if not "%TESTS_EXIT%"=="0" echo RESULT: FAILED - tests failed or a run did not start. Exit code %TESTS_EXIT%.
echo Press any key to close.
pause >nul
endlocal & exit /b %TESTS_EXIT%

:run
echo === %~nx1
powershell -NoProfile -ExecutionPolicy RemoteSigned -Command "Import-Module Pester; $r = Invoke-Pester -Path '%~1' -Output Detailed -PassThru; if ($r -and $r.Result -eq 'Passed' -and $r.FailedCount -eq 0) { exit 0 } else { exit 1 }"
if not "%ERRORLEVEL%"=="0" set "TESTS_EXIT=1"
goto :eof
