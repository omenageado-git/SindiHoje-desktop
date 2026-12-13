// O instalador do SindiHoje para Windows, com as telas do app (ui/index.html num WebView2).
//
// Não traz o programa dentro: baixa dos Releases deste repositório a versão mais nova (o mesmo
// SindiHoje-Setup-x.exe que o app usa para se atualizar), confere o SHA-512 do latest.yml e o
// roda em silêncio (/S) com a permissão do Windows. Assim o arquivo baixado no site é pequeno,
// a barra mostra o download de verdade e a atualização automática do app não muda.
//
// C# 5 de propósito: compila com o csc do .NET Framework 4.8, que já vem no Windows
// (compilar.ps1), sem instalar nada. As bibliotecas do WebView2 e as telas vão dentro do .exe.
using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Win32;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

static class Programa
{
    public const string Releases = "https://github.com/omenageado-git/SindiHoje-desktop/releases";

    /// A pasta de trabalho: telas, o carregador do WebView2, os dados dele e o download.
    public static readonly string Pasta = Path.Combine(Path.GetTempPath(), "SindiHoje-Instalador");

    [STAThread]
    static void Main()
    {
        // As bibliotecas do WebView2 vêm de dentro do .exe: precisa estar ligado antes de
        // qualquer método que as use ser compilado (por isso Abrir fica em outro método).
        AppDomain.CurrentDomain.AssemblyResolve += (s, e) =>
        {
            string nome = new AssemblyName(e.Name).Name + ".dll";
            byte[] bytes = Recurso("lib/" + nome);
            return bytes == null ? null : Assembly.Load(bytes);
        };
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Abrir();
    }

    [MethodImpl(MethodImplOptions.NoInlining)]
    static void Abrir()
    {
        Directory.CreateDirectory(Path.Combine(Pasta, "ui"));
        foreach (string nome in Assembly.GetExecutingAssembly().GetManifestResourceNames())
        {
            if (nome.StartsWith("ui/"))
                File.WriteAllBytes(Path.Combine(Pasta, "ui", nome.Substring(3)), Recurso(nome));
        }
        File.WriteAllBytes(Path.Combine(Pasta, "WebView2Loader.dll"), Recurso("lib/WebView2Loader.dll"));
        CoreWebView2Environment.SetLoaderDllFolderPath(Pasta);
        Application.Run(new Janela());
    }

    public static byte[] Recurso(string nome)
    {
        using (Stream s = Assembly.GetExecutingAssembly().GetManifestResourceStream(nome))
        {
            if (s == null) return null;
            using (MemoryStream m = new MemoryStream())
            {
                s.CopyTo(m);
                return m.ToArray();
            }
        }
    }
}

class Janela : Form
{
    readonly WebView2 tela = new WebView2();
    bool ocupado;

    [DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(IntPtr janela, int atributo, ref int valor, int tamanho);

    public Janela()
    {
        Text = "Instalar o SindiHoje";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        FormBorderStyle = FormBorderStyle.FixedSingle;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Color.FromArgb(0xF8, 0xFB, 0xFA);
        // 720×480 na escala da tela (o programa declara que entende escala no manifesto).
        float escala;
        using (Graphics g = CreateGraphics()) escala = g.DpiX / 96f;
        ClientSize = new Size((int)(720 * escala), (int)(480 * escala));
        tela.Dock = DockStyle.Fill;
        tela.DefaultBackgroundColor = BackColor;
        Controls.Add(tela);
        Load += async (s, e) => await Iniciar();
    }

    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        // No Windows 11, a barra de título na cor do fundo do app, com o texto em grafite.
        int fundo = 0xFAFBF8, texto = 0x26271C;
        DwmSetWindowAttribute(Handle, 35, ref fundo, 4);
        DwmSetWindowAttribute(Handle, 36, ref texto, 4);
        DwmSetWindowAttribute(Handle, 34, ref fundo, 4);
    }

    async Task Iniciar()
    {
        try
        {
            var ambiente = await CoreWebView2Environment.CreateAsync(null, Path.Combine(Programa.Pasta, "webview"));
            await tela.EnsureCoreWebView2Async(ambiente);
        }
        catch (Exception)
        {
            // Sem o WebView2 (Windows 10 muito antigo): o instalador completo, com as telas do Windows.
            MessageBox.Show(
                "Vamos abrir a página com o instalador completo do SindiHoje. Baixe o arquivo SindiHoje-Setup e abra.",
                "Instalar o SindiHoje");
            Process.Start(Programa.Releases + "/latest");
            Close();
            return;
        }
        var core = tela.CoreWebView2;
        core.Settings.AreDevToolsEnabled = false;
        core.Settings.AreDefaultContextMenusEnabled = false;
        core.Settings.IsZoomControlEnabled = false;
        core.Settings.IsStatusBarEnabled = false;
        core.SetVirtualHostNameToFolderMapping("instalador.sindihoje", Path.Combine(Programa.Pasta, "ui"),
            CoreWebView2HostResourceAccessKind.Allow);
        core.WebMessageReceived += async (s, e) => await Mensagem(e.TryGetWebMessageAsString());
        // O foco no conteúdo, para o Enter apertar o botão da tela.
        core.NavigationCompleted += (s, e) => tela.Focus();
        core.Navigate("https://instalador.sindihoje/index.html");
    }

    void Mostrar(string json)
    {
        if (tela.CoreWebView2 != null) tela.CoreWebView2.PostWebMessageAsJson(json);
    }

    async Task Mensagem(string acao)
    {
        if (acao == "pronta") Mostrar("{\"tela\":\"inicio\",\"instalado\":" + (ExeInstalado() != null ? "true" : "false") + "}");
        else if (acao == "instalar" && !ocupado) await Instalar();
        else if (acao == "abrir") AbrirApp();
        else if (acao == "fechar") Close();
    }

    async Task Instalar()
    {
        ocupado = true;
        try
        {
            Mostrar("{\"tela\":\"baixando\",\"feito\":0,\"total\":0}");
            string arquivo;
            try
            {
                arquivo = await Baixar();
            }
            catch (InvalidDataException)
            {
                Mostrar("{\"tela\":\"erro\",\"motivo\":\"arquivo\"}");
                return;
            }
            catch (Exception)
            {
                Mostrar("{\"tela\":\"erro\",\"motivo\":\"internet\"}");
                return;
            }

            Mostrar("{\"tela\":\"permissao\"}");
            Process instalador;
            try
            {
                // Pede a permissão do Windows (o Start volta depois do Sim) e instala em silêncio.
                instalador = await Task.Run(() => Process.Start(new ProcessStartInfo(arquivo, "/S")
                {
                    Verb = "runas",
                    UseShellExecute = true,
                }));
            }
            catch (Win32Exception)
            {
                Mostrar("{\"tela\":\"erro\",\"motivo\":\"permissao\"}");
                return;
            }
            Activate();
            Mostrar("{\"tela\":\"instalando\"}");
            await Task.Run(() => instalador.WaitForExit());
            bool deuCerto = instalador.ExitCode == 0 && ExeInstalado() != null;
            try { File.Delete(arquivo); } catch (IOException) { }
            Mostrar(deuCerto ? "{\"tela\":\"pronto\"}" : "{\"tela\":\"erro\",\"motivo\":\"instalacao\"}");
        }
        finally
        {
            ocupado = false;
        }
    }

    /// Baixa o instalador da última versão, com a barra, e confere o SHA-512 do latest.yml.
    async Task<string> Baixar()
    {
        ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12 | (SecurityProtocolType)12288;
        using (WebClient web = new WebClient())
        {
            web.Headers[HttpRequestHeader.UserAgent] = "SindiHoje-Instalador";
            string yml = await web.DownloadStringTaskAsync(Programa.Releases + "/latest/download/latest.yml");
            string nome = Regex.Match(yml, @"^path:\s*(\S+)\s*$", RegexOptions.Multiline).Groups[1].Value;
            string sha = Regex.Match(yml, @"^sha512:\s*(\S+)\s*$", RegexOptions.Multiline).Groups[1].Value;
            if (nome == "" || sha == "" || nome.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
                throw new InvalidDataException("latest.yml sem path ou sha512");

            string arquivo = Path.Combine(Programa.Pasta, nome);
            long ultimo = 0;
            web.DownloadProgressChanged += (s, e) =>
            {
                // No máximo uma atualização da barra a cada 1% (o evento vem a cada pedacinho).
                if (e.BytesReceived - ultimo < e.TotalBytesToReceive / 100) return;
                ultimo = e.BytesReceived;
                Mostrar("{\"tela\":\"baixando\",\"feito\":" + e.BytesReceived + ",\"total\":" + e.TotalBytesToReceive + "}");
            };
            await web.DownloadFileTaskAsync(Programa.Releases + "/latest/download/" + nome, arquivo);

            string conferido = await Task.Run(() =>
            {
                using (SHA512 hash = SHA512.Create())
                using (FileStream f = File.OpenRead(arquivo))
                    return Convert.ToBase64String(hash.ComputeHash(f));
            });
            if (conferido != sha)
            {
                File.Delete(arquivo);
                throw new InvalidDataException("SHA-512 diferente do latest.yml");
            }
            return arquivo;
        }
    }

    /// O SindiHoje.exe instalado, pelo registro de desinstalação (vale se mudaram a pasta).
    static string ExeInstalado()
    {
        foreach (RegistryHive raiz in new[] { RegistryHive.LocalMachine, RegistryHive.CurrentUser })
        {
            using (RegistryKey chave = RegistryKey.OpenBaseKey(raiz, RegistryView.Registry64))
            using (RegistryKey lista = chave.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Uninstall"))
            {
                if (lista == null) continue;
                foreach (string nome in lista.GetSubKeyNames())
                {
                    using (RegistryKey app = lista.OpenSubKey(nome))
                    {
                        // O electron-builder grava "SindiHoje 2.0.7": o nome e a versão.
                        string exibido = app == null ? "" : (app.GetValue("DisplayName") as string) ?? "";
                        if (exibido != "SindiHoje" && !exibido.StartsWith("SindiHoje ")) continue;
                        // O SindiHoje.exe fica na pasta do desinstalador ("…\Uninstall SindiHoje.exe"
                        // /allusers). O DisplayIcon não serve: é o uninstallerIcon.ico.
                        string desinstalar = (app.GetValue("UninstallString") as string) ?? "";
                        Match caminho = Regex.Match(desinstalar, "^\"([^\"]+)\"");
                        if (!caminho.Success) continue;
                        string exe = Path.Combine(Path.GetDirectoryName(caminho.Groups[1].Value), "SindiHoje.exe");
                        if (File.Exists(exe)) return exe;
                    }
                }
            }
        }
        string padrao = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles), "SindiHoje", "SindiHoje.exe");
        return File.Exists(padrao) ? padrao : null;
    }

    void AbrirApp()
    {
        // Abre com o usuário comum (este programa não roda como administrador).
        string exe = ExeInstalado();
        if (exe != null) Process.Start(new ProcessStartInfo(exe) { UseShellExecute = true });
        Close();
    }
}
