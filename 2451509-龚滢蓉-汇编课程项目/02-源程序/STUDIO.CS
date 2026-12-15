using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Media;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;

class Studio : Form
{
    readonly string home = AppDomain.CurrentDomain.BaseDirectory;
    readonly string temp = Path.Combine(Path.GetTempPath(), "PulseVM-" + Guid.NewGuid().ToString("N"));
    readonly Color ink = Color.FromArgb(24, 49, 51), teal = Color.FromArgb(13, 109, 95);
    readonly Panel preview = new Panel();
    readonly NumericUpDown seed, bpm;
    readonly ComboBox mode, bars;
    readonly ComboBox[] tones = new ComboBox[4];
    readonly TextBox theme, chords;
    readonly Button generate, listen, save;
    readonly Label status, summary;
    readonly Random random = new Random();
    readonly Timer poll = new Timer();
    SoundPlayer player;
    DateTime playEnd;
    string phrase = "", latest, emulator;
    bool busy, closing, playing;

    [STAThread] static void Main() { Application.EnableVisualStyles(); Application.Run(new Studio()); }
    T Put<T>(T c, int x, int y, int w, int h) where T : Control {
        c.SetBounds(x,y,w,h); Controls.Add(c); return c;
    }
    Label Caption(string text,int x,int y,int w) {
        return Put(new Label { Text=text, ForeColor=ink, AutoEllipsis=true },x,y,w,24);
    }
    NumericUpDown Number(int x,int y,int lo,int hi,int value,int width) {
        return Put(new NumericUpDown { Minimum=lo, Maximum=hi, Value=value },x,y,width,28);
    }
    ComboBox Choice(int x,int y,int width,string[] items,int index) {
        var c=Put(new ComboBox { DropDownStyle=ComboBoxStyle.DropDownList },x,y,width,28);
        c.Items.AddRange(items); c.SelectedIndex=index; return c;
    }
    Button ActionButton(string title,int x,int y,int w,bool primary=false) {
        var b=Put(new Button { Text=title, FlatStyle=FlatStyle.Flat, Cursor=Cursors.Hand },x,y,w,34);
        b.BackColor=primary?teal:Color.White; b.ForeColor=primary?Color.White:ink;
        b.FlatAppearance.BorderColor=primary?teal:Color.Silver; return b;
    }
    public Studio() {
        Text="PulseVM · 算法作曲台"; Font=new Font("Microsoft YaHei UI",10); BackColor=Color.FromArgb(247,246,240);
        AutoScaleMode=AutoScaleMode.Dpi; AutoScaleDimensions=new SizeF(96,96); ClientSize=new Size(750,500);
        StartPosition=FormStartPosition.CenterScreen; FormBorderStyle=FormBorderStyle.FixedDialog; MaximizeBox=false;
        var heading=Caption("PulseVM   算法作曲台",24,16,680); heading.AutoSize=true; heading.Font=new Font(Font.FontFamily,18,FontStyle.Bold);
        Caption("生成参数",24,66,200).Font=new Font(Font,FontStyle.Bold);
        Caption("种子",24,98,60); seed=Number(89,95,0,65535,42,97);
        ActionButton("换一个",195,92,78).Click+=(o,e)=>seed.Value=random.Next(65536);
        Caption("速度",24,142,60); bpm=Number(89,139,60,200,120,97); Caption("BPM",198,143,70);
        Caption("调式",24,185,60); mode=Choice(89,181,96,new[]{"大调","自然小调"},1);
        bars=Choice(195,181,84,new[]{"4 小节","8 小节","12 小节","16 小节"},1);
        Caption("主题简谱",24,227,75); theme=Put(new TextBox(),104,224,175,28);
        Caption("留空自动作曲，或输入 8 位，如 13212.3.",24,257,330);
        Caption("和弦级数",24,294,78); chords=Put(new TextBox { Text="1645" },104,291,175,28);
        Caption("每位对应一小节，取值 1–7。",24,324,305);
        Caption("声部音色",344,66,240).Font=new Font(Font,FontStyle.Bold);
        string[] parts={"旋律","分解和弦","弱拍和声","低音"}, wave={"正弦波","方波","锯齿波","三角波"};
        int[] defaults={0,2,1,3};
        for(int i=0;i<4;i++) {
            int x=344+196*(i%2),y=99+62*(i/2);
            Caption(parts[i],x,y,180); tones[i]=Choice(x,y+21,168,wave,defaults[i]);
        }
        Caption("生成结果 · 初始主题",344,230,340).Font=new Font(Font,FontStyle.Bold);
        Put(preview,344,255,364,90); preview.Paint+=DrawTheme;
        summary=Caption("生成后显示八个音符的位置与高低。",344,352,395);
        generate=ActionButton("生成音乐",24,397,129,true); listen=ActionButton("试听",165,397,90);
        save=ActionButton("导出 WAV…",268,397,127); listen.Enabled=save.Enabled=false;
        status=Caption("准备就绪，可以直接使用默认参数。",24,453,701);
        generate.Click+=async (o,e)=>await Generate(); listen.Click+=(o,e)=>TogglePlay(); save.Click+=(o,e)=>Export();
        poll.Interval=150; poll.Tick+=(o,e)=>{ if(DateTime.UtcNow>=playEnd) StopAudio(); };
        FormClosing+=(o,e)=>{ if(busy){ closing=true; e.Cancel=true; status.Text="正在结束生成…"; } };
        FormClosed+=(o,e)=>{ StopAudio(); if(player!=null) player.Dispose(); if(Directory.Exists(temp)) Directory.Delete(temp,true); };
        EventHandler edited=(o,e)=>{ if(latest!=null&&!busy) status.Text="参数已更改。点击生成更新音乐，试听与导出仍使用上次结果。"; };
        theme.TextChanged+=edited; chords.TextChanged+=edited; seed.ValueChanged+=edited; bpm.ValueChanged+=edited;
        foreach(var box in tones.Concat(new[]{mode,bars})) box.SelectedIndexChanged+=edited;
        AcceptButton=generate;
    }
    void DrawTheme(object sender,PaintEventArgs e) {
        var g=e.Graphics; float w=preview.ClientSize.Width/8f,h=preview.ClientSize.Height;
        g.Clear(ink);
        using(var grid=new Pen(Color.FromArgb(56,82,82))) using(var note=new SolidBrush(Color.FromArgb(128,226,184))) {
            for(int i=0;i<8;i++){
                g.DrawLine(grid,i*w,0,i*w,h);
                if(phrase.Length!=8) continue;
                char c=phrase[i]; float y=c=='.'?h/2:h*.72f-(c-'1')*h*.083f;
                if(c!='.') g.FillRectangle(note,i*w+4,y,w-8,h*.11f);
                g.DrawString(c=='.'?"休":c.ToString(),Font,Brushes.White,i*w+6,h*.77f);
            }
        }
    }
    string FindDosBox() {
        foreach(var root in new[]{Environment.SpecialFolder.ProgramFilesX86,Environment.SpecialFolder.ProgramFiles}) {
            string p=Path.Combine(Environment.GetFolderPath(root),@"DOSBox-0.74\DOSBox.exe"); if(File.Exists(p)) return p;
        }
        using(var d=new OpenFileDialog { Title="选择 DOSBox 程序",Filter="DOSBox|DOSBox.exe" })
            return d.ShowDialog(this)==DialogResult.OK?d.FileName:null;
    }
    byte[] Settings(string melody,string roots) {
        var b=new System.Collections.Generic.List<byte>{(byte)bpm.Value};
        b.AddRange(melody.Length==0?new byte[8]:Encoding.ASCII.GetBytes(melody));
        b.AddRange(new byte[]{1,(byte)mode.SelectedIndex});
        for(byte i=0;i<4;i++) b.AddRange(new byte[]{2,i,(byte)tones[i].SelectedIndex});
        b.AddRange(new byte[]{3,7,(byte)(bars.SelectedIndex+1)});
        for(int i=0;i<4;i++) b.AddRange(new byte[]{4,(byte)(roots[i]-'1'),5,(byte)(i%2)});
        b.AddRange(new byte[]{6,8,0}); return b.ToArray();
    }
    async Task Generate() {
        string m=theme.Text.Trim(),r=chords.Text.Trim(); int n=(int)seed.Value,tempo=(int)bpm.Value;
        if(m!=""&&!Regex.IsMatch(m,@"\A[1-8.]{8}\z")) { status.Text="主题需要 8 位：1–8 表示音级，英文句点表示休止。"; theme.Focus(); return; }
        if(!Regex.IsMatch(r,@"\A[1-7]{4}\z")) { status.Text="请输入四个和弦级数，例如 1645。"; chords.Focus(); return; }
        if(emulator==null) emulator=FindDosBox(); if(emulator==null) return;
        byte[] packet=Settings(m,r); int seconds=(bars.SelectedIndex+1)*4*240;
        string folder=Path.Combine(temp,Guid.NewGuid().ToString("N"));
        StopAudio(); busy=true; generate.Enabled=listen.Enabled=save.Enabled=false; status.Text="正在用汇编引擎生成四声部音乐…";
        try {
            string result=await Task.Run(()=>Render(folder,n,packet));
            if(player!=null) player.Dispose(); latest=Path.Combine(folder,"PULSE.WAV"); player=new SoundPlayer(latest);
            phrase=result; preview.Invalidate();
            summary.Text=String.Format("种子 {0}   ·   {1} BPM   ·   约 {2:0.#} 秒",n,tempo,(double)seconds/tempo);
            status.Text="音乐已生成，可以试听或另存 WAV。";
        } catch(Exception ex) { status.Text="生成失败："+ex.Message; }
        finally { busy=false; generate.Enabled=true; listen.Enabled=save.Enabled=latest!=null; if(closing) Close(); }
    }
    string Render(string dir,int n,byte[] settings) {
        Directory.CreateDirectory(dir);
        foreach(string f in new[]{"PULSE.COM","PULSE.CNF"}) File.Copy(Path.Combine(home,f),Path.Combine(dir,f));
        File.WriteAllBytes(Path.Combine(dir,"SCORE.BIN"),settings);
        string cmd=String.Format("-conf PULSE.CNF -noconsole -c \"mount c .\" -c \"c:\" -c \"pulse.com {0} /G /W > notes.txt\" -c \"exit\"",n);
        var info=new ProcessStartInfo(emulator,cmd){WorkingDirectory=dir,UseShellExecute=false,CreateNoWindow=true,WindowStyle=ProcessWindowStyle.Hidden};
        info.EnvironmentVariables["SDL_VIDEODRIVER"]="dummy"; info.EnvironmentVariables["SDL_AUDIODRIVER"]="dummy";
        using(var p=Process.Start(info)){ if(!p.WaitForExit(90000)){p.Kill();p.WaitForExit();throw new IOException("DOSBox 超时");} }
        string file=Path.Combine(dir,"PULSE.WAV");
        if(!File.Exists(file)||new FileInfo(file).Length<45) throw new IOException("没有收到完整音频，请检查 DOSBox。");
        using(var reader=new BinaryReader(File.OpenRead(file))){reader.BaseStream.Position=40;if(reader.ReadUInt32()!=reader.BaseStream.Length-44)throw new IOException("音频长度异常");}
        var match=Regex.Match(File.ReadAllText(Path.Combine(dir,"NOTES.TXT")),@"degrees\): ([1-8.]{8})");
        if(!match.Success)throw new IOException("无法读取生成的主题"); return match.Groups[1].Value;
    }
    void TogglePlay() {
        if(playing){StopAudio();return;}
        try { player.Load(); player.Play(); playing=true; listen.Text="停止";
            playEnd=DateTime.UtcNow.AddSeconds((new FileInfo(latest).Length-44)/18357.0); poll.Start();
        } catch(Exception ex){status.Text="播放失败："+ex.Message;}
    }
    void StopAudio(){poll.Stop();if(player!=null)player.Stop();playing=false;listen.Text="试听";}
    void Export(){using(var d=new SaveFileDialog{Title="导出生成的音乐",Filter="WAV 音频|*.wav",FileName="PulseVM.wav",DefaultExt="wav"}){
        if(d.ShowDialog(this)!=DialogResult.OK)return;
        try{File.Copy(latest,d.FileName,true);status.Text="已导出到 "+d.FileName;}catch(Exception ex){status.Text="导出失败："+ex.Message;}
    }}
}
