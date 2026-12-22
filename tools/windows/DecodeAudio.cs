// Standalone Windows helper for the standard (non-.NET) Godot editor and player.
using System;
using System.IO;
using System.Threading;
using Windows.Foundation;
using Windows.Media.MediaProperties;
using Windows.Media.Transcoding;
using Windows.Storage;

static class DecodeAudio
{
    static T Wait<T>(IAsyncOperation<T> operation)
    {
        using (var done = new ManualResetEventSlim())
        {
            operation.Completed = (sender, status) => done.Set();
            done.Wait();
            return operation.GetResults();
        }
    }

    static int Main(string[] args)
    {
        // Godot reserves a fresh, empty temporary file for each invocation.
        if (args.Length != 2 || !File.Exists(args[0]) || !File.Exists(args[1]))
            return 1;
        try
        {
            if (new FileInfo(args[1]).Length != 0 || !args[1].EndsWith(".wav", StringComparison.OrdinalIgnoreCase))
                return 1;
            var source = Wait(StorageFile.GetFileFromPathAsync(Path.GetFullPath(args[0])));
            var target = Wait(StorageFile.GetFileFromPathAsync(Path.GetFullPath(args[1])));
            var profile = MediaEncodingProfile.CreateWav(AudioEncodingQuality.High);
            profile.Audio = AudioEncodingProperties.CreatePcm(44100, 2, 16);
            var decoder = new MediaTranscoder();
            var job = Wait(decoder.PrepareFileTranscodeAsync(source, target, profile));
            if (!job.CanTranscode)
                return 1;
            using (var done = new ManualResetEventSlim())
            {
                var action = job.TranscodeAsync();
                action.Completed = (sender, status) => done.Set();
                done.Wait();
                action.GetResults();
            }
            return 0;
        }
        catch (Exception error)
        {
            Console.Error.WriteLine(error.Message);
            return 1;
        }
    }
}
