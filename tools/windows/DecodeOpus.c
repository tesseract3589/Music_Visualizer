// Local Ogg Opus -> 48 kHz stereo PCM. libopusfile applies pre-skip, end
// trimming and output gain, so playback and MIDI alignment share one clock.
#include <windows.h>
#include <stdint.h>
#include <stdio.h>
#include <wchar.h>
#include <opusfile.h>

static int decode(OggOpusFile *input, FILE *out) {
    ogg_int64_t frames = op_pcm_total(input, -1);
    if (frames <= 0 || frames > (INT32_MAX - 44) / 4) return 1;
    uint32_t bytes = (uint32_t)frames * 4;
    // Little-endian RIFF, PCM, two channels, four bytes per sample frame.
    const uint32_t header[] = {
        0x46464952, 36 + bytes, 0x45564157, 0x20746d66, 16, 0x00020001,
        48000, 48000 * 4, 0x00100004, 0x61746164, bytes
    };
    if (fwrite(header, sizeof(header), 1, out) != 1) return 1;
    opus_int16 pcm[2 * 5760];
    for (;;) {
        int n = op_read_stereo(input, pcm, sizeof(pcm) / sizeof(*pcm));
        if (n == 0) return frames != 0;
        if (n < 0 || n > frames || fwrite(pcm, 4, n, out) != (size_t)n) return 1;
        frames -= n;
    }
}

int wmain(int argc, wchar_t **argv) {
    if (argc != 3) return 1;
    const wchar_t *ext = wcsrchr(argv[2], L'.');
    if (!ext || _wcsicmp(ext, L".wav") != 0) return 1;
    // Godot supplies an existing, empty temporary file. Never truncate a file.
    FILE *out = _wfopen(argv[2], L"r+b");
    if (!out) return 1;
    int result = 1;
    char path[32768 * 3];
    if (fgetc(out) == EOF && feof(out) && fseek(out, 0, SEEK_SET) == 0 &&
        WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, argv[1], -1,
                            path, sizeof(path), NULL, NULL)) {
        OggOpusFile *input = op_open_file(path, NULL);
        if (input) {
            result = decode(input, out);
            op_free(input);
        }
    }
    return fclose(out) == 0 ? result : 1;
}
