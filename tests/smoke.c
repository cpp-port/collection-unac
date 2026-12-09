#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unac.h>

static int check(const char *input, const char *expected)
{
    char *output = NULL;
    size_t length = 0;
    int result = unac_string("UTF-8", input, strlen(input), &output, &length);
    int failed = result != 0 || output == NULL
        || length != strlen(expected) || memcmp(output, expected, length) != 0;
    if (failed)
        fprintf(stderr, "unac_string failed: result=%d length=%lu\n", result, (unsigned long)length);
    free(output);
    return failed;
}

int main(void)
{
    if (strcmp(unac_version(), "1.8.0") != 0)
        return 1;
    if (check("", "") || check("plain text", "plain text")
        || check("caf\xc3\xa9", "cafe")
        || check("S\xc3\xa3o Tom\xc3\xa9", "Sao Tome")
        || check("e\xcc\x81", "e\xcc\x81"))
        return 1;
    puts("unac 1.8.0: UTF-8 accent-removal checks passed");
    return 0;
}
