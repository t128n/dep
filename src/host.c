#ifdef _WIN32
#ifndef UNICODE
#define UNICODE
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>

#define LOG_LIMIT (10 * 1024 * 1024)
#define GRACE_MS 20000

static struct {
  WCHAR *name, *command, *folder, *log, *old_log;
  int must_stay;
  SERVICE_STATUS_HANDLE service;
  HANDLE stop;
} host;

static WCHAR *wide(const char *text, size_t length) {
  int size = MultiByteToWideChar(CP_UTF8, 0, text, (int)length, NULL, 0);
  WCHAR *out = HeapAlloc(GetProcessHeap(), HEAP_ZERO_MEMORY, (size + 3) * sizeof(WCHAR));
  if (!out) ExitProcess(ERROR_OUTOFMEMORY);
  MultiByteToWideChar(CP_UTF8, 0, text, (int)length, out, size);
  return out;
}

static void report(DWORD state, DWORD error, DWORD exit_code) {
  SERVICE_STATUS s = { SERVICE_WIN32_OWN_PROCESS, state, 0, error, exit_code, 0, 0 };
  if (state == SERVICE_RUNNING) s.dwControlsAccepted = SERVICE_ACCEPT_STOP | SERVICE_ACCEPT_SHUTDOWN;
  if (state == SERVICE_START_PENDING || state == SERVICE_STOP_PENDING) s.dwWaitHint = GRACE_MS + 10000;
  SetServiceStatus(host.service, &s);
}

static DWORD WINAPI on_control(DWORD control, DWORD type, void *data, void *context) {
  (void)type; (void)data; (void)context;
  if (control == SERVICE_CONTROL_INTERROGATE) return NO_ERROR;
  if (control != SERVICE_CONTROL_STOP && control != SERVICE_CONTROL_SHUTDOWN) return ERROR_CALL_NOT_IMPLEMENTED;
  report(SERVICE_STOP_PENDING, 0, 0);
  SetEvent(host.stop);
  return NO_ERROR;
}

static BOOL WINAPI outlive_ctrl_c(DWORD event) { return event == CTRL_C_EVENT; }

static HANDLE open_log(void) {
  return CreateFileW(host.log, FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
}

static DWORD WINAPI copy_output(void *pipe) {
  static char buffer[65536];
  HANDLE log = open_log();
  LARGE_INTEGER size = { 0 };
  GetFileSizeEx(log, &size);
  for (DWORD got, put; ReadFile(pipe, buffer, sizeof buffer, &got, NULL);) {
    if (size.QuadPart + got > LOG_LIMIT) {
      CloseHandle(log);
      MoveFileExW(host.log, host.old_log, MOVEFILE_REPLACE_EXISTING);
      log = open_log();
      size.QuadPart = 0;
    }
    WriteFile(log, buffer, got, &put, NULL);
    size.QuadPart += got;
  }
  CloseHandle(log);
  return 0;
}

static DWORD start(HANDLE job, PROCESS_INFORMATION *app, HANDLE *copier) {
  SECURITY_ATTRIBUTES inherit = { sizeof inherit, NULL, TRUE };
  HANDLE output, input;
  STARTUPINFOW s = { .cb = sizeof s, .dwFlags = STARTF_USESTDHANDLES };
  if (!CreatePipe(&output, &input, &inherit, 0)) return GetLastError();
  SetHandleInformation(output, HANDLE_FLAG_INHERIT, 0);
  s.hStdInput = CreateFileW(L"NUL", GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, &inherit, OPEN_EXISTING, 0, NULL);
  s.hStdOutput = s.hStdError = input;
  BOOL started = CreateProcessW(NULL, host.command, NULL, NULL, TRUE, CREATE_SUSPENDED, NULL, host.folder, &s, app);
  DWORD error = started ? 0 : GetLastError();
  CloseHandle(input);
  CloseHandle(s.hStdInput);
  if (error) return error;
  if (!AssignProcessToJobObject(job, app->hProcess)) {
    error = GetLastError();
    TerminateProcess(app->hProcess, error);
    return error;
  }
  *copier = CreateThread(NULL, 0, copy_output, output, 0, NULL);
  ResumeThread(app->hThread);
  return 0;
}

static void WINAPI service_main(DWORD count, WCHAR **words) {
  (void)count; (void)words;
  host.stop = CreateEventW(NULL, TRUE, FALSE, NULL);
  host.service = RegisterServiceCtrlHandlerExW(host.name, on_control, NULL);
  if (!host.service) return;
  report(SERVICE_START_PENDING, 0, 0);
  AllocConsole();
  SetConsoleCtrlHandler(outlive_ctrl_c, TRUE);

  HANDLE job = CreateJobObjectW(NULL, NULL), copier = NULL;
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION limits = { .BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE };
  SetInformationJobObject(job, JobObjectExtendedLimitInformation, &limits, sizeof limits);
  PROCESS_INFORMATION app;
  DWORD error = start(job, &app, &copier), code = 0;
  if (error) { report(SERVICE_STOPPED, error, 0); return; }
  report(SERVICE_RUNNING, 0, 0);

  HANDLE either[] = { app.hProcess, host.stop };
  int is_asked = WaitForMultipleObjects(2, either, FALSE, INFINITE) != WAIT_OBJECT_0;
  if (is_asked) {
    GenerateConsoleCtrlEvent(CTRL_C_EVENT, 0);
    WaitForSingleObject(app.hProcess, GRACE_MS);
  }
  GetExitCodeProcess(app.hProcess, &code);
  TerminateJobObject(job, 1);
  WaitForSingleObject(copier, 5000);
  if (is_asked) report(SERVICE_STOPPED, 0, 0);
  else if (code) report(SERVICE_STOPPED, ERROR_SERVICE_SPECIFIC_ERROR, code);
  else report(SERVICE_STOPPED, host.must_stay ? ERROR_PROCESS_ABORTED : 0, 0);
}

int dep_host(const char *name, size_t name_size, const char *command, size_t command_size, const char *folder, size_t folder_size,
             const char *env, size_t env_size, const char *log, size_t log_size, int must_stay) {
  host.name = wide(name, name_size);
  host.command = wide(command, command_size);
  host.folder = wide(folder, folder_size);
  host.log = wide(log, log_size);
  host.old_log = wide(log, log_size);
  lstrcatW(host.old_log, L".1");
  host.must_stay = must_stay;
  for (WCHAR *entry = wide(env, env_size); *entry; entry += lstrlenW(entry) + 1) {
    WCHAR *value = entry;
    while (*value && *value != L'=') value++;
    if (!*value) continue;
    *value = 0;
    SetEnvironmentVariableW(entry, value + 1);
    *value = L'=';
  }
  SERVICE_TABLE_ENTRYW table[] = { { host.name, service_main }, { NULL, NULL } };
  return StartServiceCtrlDispatcherW(table) ? 0 : (int)GetLastError();
}
#else
#include <stddef.h>
int dep_host(const char *name, size_t name_size, const char *command, size_t command_size, const char *folder, size_t folder_size,
             const char *env, size_t env_size, const char *log, size_t log_size, int must_stay) {
  (void)name; (void)name_size; (void)command; (void)command_size; (void)folder; (void)folder_size;
  (void)env; (void)env_size; (void)log; (void)log_size; (void)must_stay;
  return -1;
}
#endif
