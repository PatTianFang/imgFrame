using System;
using System.Diagnostics;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Windows.Forms;

[assembly: AssemblyTitle("FrameStudio")]
[assembly: AssemblyProduct("FrameStudio")]

internal static class Launcher
{
    [STAThread]
    private static int Main()
    {
        string folder = Path.Combine(Path.GetTempPath(), "FrameStudio-" + Guid.NewGuid().ToString("N"));
        try
        {
            using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("FrameStudio.zip"))
            using (var archive = new ZipArchive(stream, ZipArchiveMode.Read))
            {
                archive.ExtractToDirectory(folder);
            }

            var start = new ProcessStartInfo(Path.Combine(folder, "FrameStudio.exe"))
            {
                WorkingDirectory = folder,
                UseShellExecute = false
            };
            using (var editor = Process.Start(start))
            {
                editor.WaitForExit();
                return editor.ExitCode;
            }
        }
        catch (Exception error)
        {
            MessageBox.Show("无法启动 FrameStudio。\n" + error.Message, "FrameStudio",
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
        finally
        {
            // Each instance owns just its own extraction directory.
            try { Directory.Delete(folder, true); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}
