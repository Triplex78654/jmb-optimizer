// « Jmb Optimizer.exe » : ouvre l'appli (Interface.ps1, à côté de l'exe) sans fenêtre noire.
// Le manifeste demande l'administrateur : Windows affiche lui-même la fenêtre d'autorisation.
// Compilé par Publier.ps1 avec le csc.exe de Windows (rien à installer).
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

static class Lanceur
{
    static void Main()
    {
        string dir = Path.GetDirectoryName(Application.ExecutablePath);
        string ps = Path.Combine(dir, "Interface.ps1");
        if (!File.Exists(ps))
        {
            MessageBox.Show("Interface.ps1 est introuvable à côté de l'exe.\nRe-extrais tout le zip dans un même dossier.", "Jmb Optimizer");
            return;
        }
        Process.Start(new ProcessStartInfo("powershell.exe", "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + ps + "\"")
        {
            UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = dir
        });
    }
}
