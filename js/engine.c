// The JavaScript engine inside bdlp. YouTube hides its links behind a script of its own, and Blood
// can't run JavaScript. This is QuickJS-ng with nothing but the language: a script here has no
// files, no network and no programs, only print(). It runs the script in the file it's given.
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include "quickjs.h"

// QuickJS's license asks to stay with every copy, so it's in here too.
#if defined(__GNUC__) || defined(__clang__)
__attribute__((used))
#endif
const char license[] =
#include "license.h"
    ;

static int out_of_time(JSContext *ctx, void *stop) {
    return time(NULL) > *(time_t *)stop;
}

static JSValue print(JSContext *ctx, JSValueConst self, int argc, JSValueConst *argv) {
    for (int i = 0; i < argc; i++) {
        size_t len;
        const char *s = JS_ToCStringLen(ctx, &len, argv[i]);
        if (!s) return JS_EXCEPTION;
        if (i) fputc(' ', stdout);
        fwrite(s, 1, len, stdout);
        JS_FreeCString(ctx, s);
    }
    fputc('\n', stdout);
    return JS_UNDEFINED;
}

static char *read_all(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    char *text = NULL;
    long size;
    if (!fseek(f, 0, SEEK_END) && (size = ftell(f)) >= 0 && !fseek(f, 0, SEEK_SET) && (text = malloc((size_t)size + 1))) {
        *len = fread(text, 1, (size_t)size, f);
        // JS_Eval wants the zero.
        text[*len] = 0;
    }
    fclose(f);
    return text;
}

int main(int argc, char **argv) {
    JSRuntime *rt = JS_NewRuntime();
    JSContext *ctx = rt ? JS_NewContext(rt) : NULL;
    if (!ctx) return 1;
    // Without a script, bdlp only wants to know if this machine can run the engine.
    if (argc < 2) return 0;

    time_t stop = time(NULL) + 30;
    JS_SetInterruptHandler(rt, out_of_time, &stop);
    JS_SetMemoryLimit(rt, (size_t)1 << 30);
    // build.sh gives the Windows program an 8 MB stack, which the others have anyway.
    JS_SetMaxStackSize(rt, 6 << 20);

    size_t len = 0;
    char *text = read_all(argv[1], &len);
    if (!text) { fprintf(stderr, "can't read the script\n"); return 1; }
    JSValue all = JS_GetGlobalObject(ctx);
    JS_SetPropertyStr(ctx, all, "print", JS_NewCFunction(ctx, print, "print", 1));
    JS_FreeValue(ctx, all);

    JSValue got = JS_Eval(ctx, text, len, "solve.js", JS_EVAL_TYPE_GLOBAL);
    int bad = JS_IsException(got);
    if (bad) {
        const char *why = JS_ToCString(ctx, JS_GetException(ctx));
        fprintf(stderr, "%s\n", why ? why : "the script failed");
    }
    // The system takes everything back faster than QuickJS would.
    fflush(stdout);
    return bad;
}
