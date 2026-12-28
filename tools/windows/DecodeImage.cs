using System;
using System.IO;
using System.Windows.Media.Imaging;

// Use Windows Imaging Component for formats without a Godot image loader.
// Open only the local stream supplied by the app, and decode a single still.
static class DecodeImage
{
    [STAThread]
    static int Main(string[] args)
    {
        if (args.Length != 2) return 1;
        try
        {
            using (var input = File.OpenRead(args[0]))
            {
                var decoder = BitmapDecoder.Create(input, BitmapCreateOptions.PreservePixelFormat, BitmapCacheOption.OnDemand);
                var frame = decoder.Frames[0];
                if ((long)frame.PixelWidth * frame.PixelHeight > 100000000) return 1;
                var png = new PngBitmapEncoder();
                png.Frames.Add(BitmapFrame.Create(new FormatConvertedBitmap(frame,
                    System.Windows.Media.PixelFormats.Bgra32, null, 0)));
                using (var output = File.Open(args[1], FileMode.Truncate, FileAccess.Write))
                    png.Save(output);
            }
            return 0;
        }
        catch (Exception) { return 1; }
    }
}
