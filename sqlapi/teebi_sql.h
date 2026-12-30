#ifndef TEEBI_SQL_H
#define TEEBI_SQL_H
#ifdef __cplusplus
extern "C" {
#endif
#ifdef _WIN32
#define TEEBI_CALL __cdecl
#else
#define TEEBI_CALL
#endif
/* UTF-8, NUL terminated. 0 = JSON, 1 = error text, -1 = no output.
   Release each non-null output once with teebi_sql_free. */
int TEEBI_CALL teebi_sql_exec(const char *sql, char **output);
void TEEBI_CALL teebi_sql_free(void *output);
#ifdef __cplusplus
}
#endif
#endif
