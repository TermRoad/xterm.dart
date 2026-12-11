/*
 * vtdump: feeds escape-sequence test cases to libvterm (the reference terminal) and prints the
 * screen each one leaves, for test/conformance (README.md).
 *
 * Input, repeated until EOF: "<cols> <rows> <length>\n" then <length> bytes.
 * Output: one JSON object per case, one per line:
 *   {"cursor":[row,col],"alt":bool,"rows":[[cell,...],...]}
 * A cell is {"t":text} plus, when not the default: "w" (width: 2 for a wide character, 0 for the
 * cell it covers), "fg" and "bg" ("i<n>" for palette index n, "#rrggbb"), "a" (attributes). Blank
 * default cells at the end of a row are left out; an empty cell's text is " ".
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <vterm.h>

static int alt_screen;

static int settermprop(VTermProp prop, VTermValue *val, void *user) {
  (void)user;
  if (prop == VTERM_PROP_ALTSCREEN) alt_screen = val->boolean;
  return 1;
}

static const VTermScreenCallbacks callbacks = {.settermprop = settermprop};

static void put_utf8(uint32_t c) {
  if (c == '"' || c == '\\') { printf("\\%c", (int)c); return; }
  if (c < 0x20 || c == 0x7f) { printf("\\u%04x", c); return; }
  if (c < 0x80) { putchar((int)c); return; }
  if (c < 0x800) { putchar(0xc0 | (c >> 6)); putchar(0x80 | (c & 0x3f)); return; }
  if (c < 0x10000) {
    putchar(0xe0 | (c >> 12)); putchar(0x80 | ((c >> 6) & 0x3f)); putchar(0x80 | (c & 0x3f));
    return;
  }
  putchar(0xf0 | (c >> 18)); putchar(0x80 | ((c >> 12) & 0x3f));
  putchar(0x80 | ((c >> 6) & 0x3f)); putchar(0x80 | (c & 0x3f));
}

/* Writes ,"key":"..." for a colour that is not the default. */
static void put_color(const char *key, const VTermColor *col, int is_default) {
  if (is_default) return;
  if (VTERM_COLOR_IS_INDEXED(col)) printf(",\"%s\":\"i%d\"", key, col->indexed.idx);
  else printf(",\"%s\":\"#%02x%02x%02x\"", key, col->rgb.red, col->rgb.green, col->rgb.blue);
}

static int is_blank(const VTermScreenCell *cell) {
  return (cell->chars[0] == 0 || cell->chars[0] == ' ') && cell->width == 1 &&
         VTERM_COLOR_IS_DEFAULT_FG(&cell->fg) && VTERM_COLOR_IS_DEFAULT_BG(&cell->bg) &&
         !cell->attrs.bold && !cell->attrs.underline && !cell->attrs.italic &&
         !cell->attrs.blink && !cell->attrs.reverse && !cell->attrs.conceal && !cell->attrs.strike;
}

static void dump(VTerm *vt, VTermScreen *screen, int rows, int cols) {
  VTermPos cursor;
  vterm_state_get_cursorpos(vterm_obtain_state(vt), &cursor);
  printf("{\"cursor\":[%d,%d],\"alt\":%s,\"rows\":[", cursor.row, cursor.col,
         alt_screen ? "true" : "false");
  for (int row = 0; row < rows; row++) {
    VTermScreenCell cells[cols];
    int last = -1;
    for (int col = 0; col < cols; col++) {
      vterm_screen_get_cell(screen, (VTermPos){.row = row, .col = col}, &cells[col]);
      if (!is_blank(&cells[col])) last = col;
    }
    printf(row ? ",[" : "[");
    for (int col = 0; col <= last; col++) {
      const VTermScreenCell *c = &cells[col];
      /* libvterm marks the cell a wide character covers with chars[0] == (uint32_t)-1. */
      int covered = c->chars[0] == (uint32_t)-1;
      printf(col ? ",{\"t\":\"" : "{\"t\":\"");
      if (covered) {
      } else if (c->chars[0] == 0) {
        putchar(' ');
      } else {
        for (int i = 0; i < VTERM_MAX_CHARS_PER_CELL && c->chars[i]; i++) put_utf8(c->chars[i]);
      }
      putchar('"');
      if (covered) printf(",\"w\":0");
      else if (c->width != 1) printf(",\"w\":%d", c->width);
      put_color("fg", &c->fg, VTERM_COLOR_IS_DEFAULT_FG(&c->fg));
      put_color("bg", &c->bg, VTERM_COLOR_IS_DEFAULT_BG(&c->bg));
      const char *names[7];
      int n = 0;
      if (c->attrs.bold) names[n++] = "bold";
      if (c->attrs.italic) names[n++] = "italic";
      if (c->attrs.underline) names[n++] = "underline";
      if (c->attrs.blink) names[n++] = "blink";
      if (c->attrs.reverse) names[n++] = "inverse";
      if (c->attrs.conceal) names[n++] = "invisible";
      if (c->attrs.strike) names[n++] = "strikethrough";
      if (n) {
        printf(",\"a\":[");
        for (int i = 0; i < n; i++) printf(i ? ",\"%s\"" : "\"%s\"", names[i]);
        putchar(']');
      }
      putchar('}');
    }
    putchar(']');
  }
  printf("]}\n");
}

int main(void) {
  int cols, rows;
  size_t length;
  while (scanf("%d %d %zu", &cols, &rows, &length) == 3) {
    if (getchar() != '\n' || cols < 1 || rows < 1 || cols > 1000 || rows > 1000) {
      fprintf(stderr, "vtdump: malformed case header\n");
      return 1;
    }
    char *bytes = malloc(length ? length : 1);
    if (!bytes || fread(bytes, 1, length, stdin) != length) {
      fprintf(stderr, "vtdump: case shorter than its length\n");
      return 1;
    }
    VTerm *vt = vterm_new(rows, cols);
    vterm_set_utf8(vt, 1);
    VTermScreen *screen = vterm_obtain_screen(vt);
    alt_screen = 0;
    vterm_screen_set_callbacks(screen, &callbacks, NULL);
    vterm_screen_enable_altscreen(screen, 1);
    vterm_screen_reset(screen, 1);
    vterm_input_write(vt, bytes, length);
    vterm_screen_flush_damage(screen);
    dump(vt, screen, rows, cols);
    vterm_free(vt);
    free(bytes);
  }
  return 0;
}
