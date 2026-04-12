#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "common.h"
#include "data_manager.h"

typedef enum DataKind {
  KIND_OUTPATIENT,
  KIND_INPATIENT,
  KIND_MEDICINE
} DataKind;

static int is_blank_line(const char* s) {
  if (!s) return 1;
  while (*s) {
    if (!isspace((unsigned char)*s)) return 0;
    s++;
  }
  return 1;
}

static int count_outpatients(void) {
  int c = 0;
  for (PatientNode* p = outpatient_head; p; p = p->next) c++;
  return c;
}

static int count_inpatients(void) {
  int c = 0;
  for (PatientNode* p = inpatient_head; p; p = p->next) c++;
  return c;
}

static int count_medicines(void) {
  int c = 0;
  for (MedicineNode* m = medicine_head; m; m = m->next) c++;
  return c;
}

static int has_outpatient_id(const char* id) {
  for (PatientNode* p = outpatient_head; p; p = p->next) {
    if (strcmp(p->id, id) == 0) return 1;
  }
  return 0;
}

static int has_inpatient_id(const char* id) {
  for (PatientNode* p = inpatient_head; p; p = p->next) {
    if (strcmp(p->id, id) == 0) return 1;
  }
  return 0;
}

static int has_medicine_id(const char* id) {
  for (MedicineNode* m = medicine_head; m; m = m->next) {
    if (strcmp(m->id, id) == 0) return 1;
  }
  return 0;
}

static int id_exists(DataKind kind, const char* id) {
  switch (kind) {
    case KIND_OUTPATIENT:
      return has_outpatient_id(id);
    case KIND_INPATIENT:
      return has_inpatient_id(id);
    case KIND_MEDICINE:
      return has_medicine_id(id);
    default:
      return 0;
  }
}

static int verify_file_ids(const char* path, DataKind kind, int* file_rows,
                           int* missing_rows) {
  FILE* fp = fopen(path, "r");
  char line[1024];
  char id[MAX_ID_LEN];

  if (!fp) {
    printf("OPEN_FAIL path=%s\n", path);
    return 0;
  }

  *file_rows = 0;
  *missing_rows = 0;

  /* skip header */
  if (!fgets(line, sizeof(line), fp)) {
    fclose(fp);
    return 1;
  }

  while (fgets(line, sizeof(line), fp)) {
    line[strcspn(line, "\r\n")] = '\0';
    if (is_blank_line(line)) continue;

    if (sscanf(line, "%31s", id) != 1) continue;

    (*file_rows)++;
    if (!id_exists(kind, id)) {
      (*missing_rows)++;
      if (*missing_rows <= 10) {
        printf("MISSING path=%s id=%s\n", path, id);
      }
    }
  }

  fclose(fp);
  return 1;
}

int main(void) {
  int ok = 1;

  int file_out = 0, miss_out = 0;
  int file_in = 0, miss_in = 0;
  int file_med = 0, miss_med = 0;

  int list_out = 0, list_in = 0, list_med = 0;

  init_system_data();

  list_out = count_outpatients();
  list_in = count_inpatients();
  list_med = count_medicines();

  ok &= verify_file_ids("data/outpatients.txt", KIND_OUTPATIENT, &file_out,
                        &miss_out);
  ok &= verify_file_ids("data/inpatients.txt", KIND_INPATIENT, &file_in,
                        &miss_in);
  ok &= verify_file_ids("data/medicines.txt", KIND_MEDICINE, &file_med,
                        &miss_med);

  printf("OUTPATIENT file_rows=%d list_nodes=%d missing=%d\n", file_out,
         list_out, miss_out);
  printf("INPATIENT file_rows=%d list_nodes=%d missing=%d\n", file_in, list_in,
         miss_in);
  printf("MEDICINE file_rows=%d list_nodes=%d missing=%d\n", file_med, list_med,
         miss_med);

  if (file_out != list_out || miss_out != 0) ok = 0;
  if (file_in != list_in || miss_in != 0) ok = 0;
  if (file_med != list_med || miss_med != 0) ok = 0;

  printf("CHAIN_DATA_CHECK=%s\n", ok ? "PASS" : "FAIL");

  free_all_data();
  return ok ? 0 : 2;
}
