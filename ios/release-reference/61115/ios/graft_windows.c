/* AI-assisted Windows CLI around Frida's upstream Mach-O grafter.
 * Modifies only the explicitly supplied working copy, never locates an IPA.
 */
#include "frida-gum.h"
#include <stdio.h>
#include <stdlib.h>
#include <errno.h>

int main(int argc, char **argv) {
  if (argc < 3) {
    fprintf(stderr, "Usage: saomd-graft.exe WORKING-COPY OFFSET [OFFSET...]\n");
    return argc == 2 && strcmp(argv[1], "--help") == 0 ? 0 : 2;
  }
  gum_init_embedded();
  GumDarwinGrafter *grafter = gum_darwin_grafter_new_from_file(argv[1], GUM_DARWIN_GRAFTER_FLAGS_NONE);
  for (int i = 2; i < argc; ++i) {
    char *end;
    errno = 0;
    unsigned long offset = strtoul(argv[i], &end, 0);
    if (errno || end == argv[i] || *end || offset == 0 || offset % 4 != 0) {
      fprintf(stderr, "Invalid aligned ARM64 offset: %s\n", argv[i]);
      g_object_unref(grafter);
      return 2;
    }
    gum_darwin_grafter_add(grafter, (guint32)offset);
  }
  GError *error = NULL;
  if (!gum_darwin_grafter_graft(grafter, &error)) {
    fprintf(stderr, "Graft failed: %s\n", error != NULL ? error->message : "unknown error");
    g_clear_error(&error);
    g_object_unref(grafter);
    return 1;
  }
  g_object_unref(grafter);
  printf("Prepared %d explicitly selected ARM64 hook locations.\n", argc - 2);
  return 0;
}
