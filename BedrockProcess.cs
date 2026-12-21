using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Collections.Generic;

// Native process owns the exact Bedrock server instance and its stdin. No global process kill.
public sealed class DediDeckBedrockProcess : IDisposable {
    private Process process;
    private StreamWriter log;
    private readonly object gate = new object();
    private readonly Queue<string> tail = new Queue<string>();
    private int tailChars;
    private bool ready, stopRequested;
    private bool logFailed;
    private static readonly Regex ReadyMarker = new Regex(@"^(?:\[[^\]]*INFO\]\s*)?Server started\.?\s*$", RegexOptions.CultureInvariant);
    public static bool IsReadyLine(string line) { return line != null && ReadyMarker.IsMatch(line); }
    public bool Ready { get { lock(gate) return ready; } }
    public bool Stopping { get { lock(gate) return stopRequested; } }
    public bool LoggingFailed { get { lock(gate) return logFailed; } }
    public bool HasExited { get { return process == null || process.HasExited; } }
    public int Id { get { return process.Id; } }
    public int ExitCode { get { return process.ExitCode; } }
    public DateTime StartedAt { get; private set; }
    public long WorkingSetBytes { get { if (HasExited) return 0; process.Refresh(); return process.WorkingSet64; } }
    public string Snapshot { get { lock(gate) return String.Join(Environment.NewLine, tail.ToArray()); } }
    private void Record(string line) {
        if (line == null) return;
        if (line.Length > 16000) line = line.Substring(0,16000) + " [line truncated]";
        lock(gate) {
            if (IsReadyLine(line)) ready = true;
            tail.Enqueue(line); tailChars += line.Length;
            while(tail.Count > 400 || tailChars > 96000) tailChars -= tail.Dequeue().Length;
            if(log != null) {
                try { log.WriteLine(line); }
                catch { logFailed=true; try {log.Dispose();}catch{} log=null; }
            }
        }
    }
    public static DediDeckBedrockProcess Launch(string exePath, string dataPath, string logPath) {
        var session = new DediDeckBedrockProcess();
        session.log = new StreamWriter(new FileStream(logPath, FileMode.CreateNew, FileAccess.Write, FileShare.Read), new UTF8Encoding(false));
        session.log.AutoFlush = true;
        try {
            var si = new ProcessStartInfo(exePath, "");
            si.WorkingDirectory = dataPath;
            si.UseShellExecute = false; si.CreateNoWindow = true;
            si.RedirectStandardInput = true; si.RedirectStandardOutput = true; si.RedirectStandardError = true;
            session.process = new Process();
            session.process.StartInfo = si;
            session.process.OutputDataReceived += delegate(object sender, DataReceivedEventArgs e) { session.Record(e.Data); };
            session.process.ErrorDataReceived += delegate(object sender, DataReceivedEventArgs e) { session.Record(e.Data); };
            if (!session.process.Start()) throw new InvalidOperationException("Bedrock server did not start.");
            session.StartedAt = DateTime.Now;
        } catch {
            if (session.process != null) session.process.Dispose();
            session.log.Dispose();
            throw;
        }
        // Once started keep the exact handle, even if an output reader fails.
        try { session.process.BeginOutputReadLine(); session.process.BeginErrorReadLine(); }
        catch(Exception ex) { session.Record("DediDeck output monitor: " + ex.Message); lock(session.gate) session.logFailed=true; }
        return session;
    }
    public void RequestStop() {
        if (HasExited) throw new InvalidOperationException("Server has already exited.");
        process.StandardInput.WriteLine("stop");
        process.StandardInput.Flush();
        lock(gate) stopRequested = true;
    }
    public void Finish() {
        // Called only once the native process has exited; no process is terminated.
        if (!HasExited) throw new InvalidOperationException("Server is still running.");
        process.WaitForExit();
        lock(gate) { if(log != null) { log.Dispose(); log=null; } }
    }
    public void Dispose() {
        if (!HasExited) throw new InvalidOperationException("Stop Bedrock before disposing its session.");
        lock(gate) { if(log != null) { log.Dispose(); log=null; } }
        if(process != null) { process.Dispose(); process=null; }
    }
}
