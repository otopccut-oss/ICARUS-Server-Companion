// Native WPF view adapter. Legacy controls remain hidden as the existing engine's state model.
using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using F = System.Windows.Forms;

public sealed class CompanionNativePage {
    public readonly StackPanel View = new StackPanel();
    public readonly List<CompanionNativeBinding> Bindings = new List<CompanionNativeBinding>();
    public readonly List<Button> Buttons = new List<Button>();
    public readonly F.TabPage Source;
    private readonly Window window;
    private bool refreshing;
    public CompanionNativePage(Window window, F.TabPage source) {
        this.window = window; Source = source;
        View.Margin = new Thickness(1,0,4,0);
        // Preserve spatial associations from the established pages, but use auto-height rows,
        // proportional columns and wrapping instead of absolute coordinates.
        var rows = new List<List<F.Control>>();
        foreach (F.Control c in source.Controls.Cast<F.Control>().OrderBy(c=>c.Top).ThenBy(c=>c.Left)) {
            if (rows.Count == 0 || c.Top - rows[rows.Count-1][0].Top > 12)
                rows.Add(new List<F.Control>());
            rows[rows.Count-1].Add(c);
        }
        StackPanel section = null;
        int sectionStart = -1;
        foreach (var row in rows) {
            int top = row.Min(c=>c.Top);
            int group = SectionFor(source.Text, top);
            if (section == null || sectionStart != group) {
                sectionStart = group;
                var card = new Border { Style = (Style)window.FindResource("Card"), Margin = new Thickness(0,0,0,12), Padding=new Thickness(16) };
                section = new StackPanel(); card.Child = section; View.Children.Add(card);
                string title = SectionTitle(source.Text, group);
                if (!String.IsNullOrEmpty(title)) {
                    var heading = new TextBlock { Text=title, FontSize=15, FontWeight=FontWeights.SemiBold, Margin=new Thickness(0,0,0,13) };
                    heading.SetResourceReference(TextBlock.ForegroundProperty,"AccentBrush"); section.Children.Add(heading);
                }
            }
            var grid = new Grid { Margin = new Thickness(0,0,0,10) };
            var sorted = row.OrderBy(c=>c.Left).ToArray();
            for (int i=0;i<sorted.Length;i++) {
                var c=sorted[i];
                // A single row fills its card. Multi-column rows retain label/field/button ratios.
                grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(Math.Max(90,c.Width),GridUnitType.Star) });
                var b = new CompanionNativeBinding(window,c,Refresh);
                Bindings.Add(b);
                if (b.Editor is Button) Buttons.Add((Button)b.Editor);
                var element=b.Element;
                element.Margin = new Thickness(0,0,i==sorted.Length-1?0:10,0);
                element.VerticalAlignment=VerticalAlignment.Center;
                Grid.SetColumn(element,i);grid.Children.Add(element);
            }
            section.Children.Add(grid);
        }
        Refresh();
    }
    private static int SectionFor(string page,int top) {
        int[] boundaries;
        switch(page) {
            case "Install": boundaries=new[]{200,260,440};break;
            case "Worlds": boundaries=new[]{285,321};break;
            case "Settings": boundaries=new[]{180,345,450};break;
            case "Network": boundaries=new[]{100,240,440};break;
            case "Diagnostics": boundaries=new[]{110,168};break;
            case "Playit": boundaries=new[]{170,260};break;
            case "Mods": boundaries=new[]{240,390,440,488,538};break;
            case "Performance": boundaries=new[]{450,638,763,910};break;
            case "Backups / Help": boundaries=new[]{128,307,397,455};break;
            case "Live log": boundaries=new[]{122};break;
            case "Events": boundaries=new[]{96};break;
            case "Administration": boundaries=new[]{240,640};break;
            case "Community": boundaries=new[]{124};break;
            case "Automation": boundaries=new[]{315,565,935,1101};break;
            default: boundaries=new int[0];break;
        }
        return boundaries.Count(n=>top>=n);
    }
    private static string SectionTitle(string page,int n) {
        string[] titles;
        switch(page) {
            case "Install": titles=new[]{"Installation paths","Install and update","Installation status","Server maintenance"};break;
            case "Worlds": titles=new[]{"Prospect library","Transfer account","World actions"};break;
            case "Settings": titles=new[]{"Identity & access","Session configuration","Apply changes","Appearance & accessibility"};break;
            case "Network": titles=new[]{"UDP configuration","Connectivity tools","Remote access guide","LAN address stability"};break;
            case "Diagnostics": titles=new[]{"Diagnostic options","Run checks","Diagnostic report"};break;
            case "Playit": titles=new[]{"Agent setup","Tunnel endpoint","Discovery report"};break;
            case "Mods": titles=new[]{"Mod library","Game installation","Safe mod copies","Storage","Restore previous versions","Comparison report"};break;
            case "Performance": titles=new[]{"Hardware readiness","Hardware & live telemetry","CPU scheduling","Guardian & recording","Windows power management"};break;
            case "Backups / Help": titles=new[]{"Backup actions","Safe operation","Transfer recovery","Help & files","Automated backups"};break;
            case "Live log": titles=new[]{"Log controls","Server output"};break;
            case "Events": titles=new[]{"Event filters","Session notifications"};break;
            case "Administration": titles=new[]{"Steam build information","Advanced session policy","Server health"};break;
            case "Community": titles=new[]{"Public beta","Feedback and support"};break;
            case "Automation": titles=new[]{"Session intelligence","Player monitoring","Offline backup schedule","Maintenance reminder","Automation history"};break;
            default: titles=new[]{page};break;
        }
        return n<titles.Length?titles[n]:"";
    }
    public void Attach(ContentControl host) { host.Content=View; }
    public void Refresh() {
        if(refreshing)return;
        refreshing=true;try { foreach(var binding in Bindings)binding.Pull(); } finally { refreshing=false; }
    }
}

public sealed class CompanionNativeBinding {
    public readonly F.Control Source;
    public readonly FrameworkElement Element;
    public readonly FrameworkElement Editor;
    public readonly PasswordBox SecretEditor;
    private bool pulling;
    private readonly Action refresh;
    private readonly bool passwordField;
    private static void Name(DependencyObject c,string value) { System.Windows.Automation.AutomationProperties.SetName(c,value); }
    public CompanionNativeBinding(Window window,F.Control source,Action refresh) {
        Source=source;this.refresh=refresh;
        if(source is F.Label) {
            var label=new TextBlock {TextWrapping=TextWrapping.Wrap,FontSize=source.Font.Size>=14?16:13};
            if(source.Font.Size>=14){label.FontWeight=FontWeights.SemiBold;label.SetResourceReference(TextBlock.ForegroundProperty,"GoldBrush");}
            else if(source.Height>=40 || source.Font.Size<=10)label.SetResourceReference(TextBlock.ForegroundProperty,"MutedBrush");
            else label.SetResourceReference(TextBlock.ForegroundProperty,"TextBrush");
            Element=Editor=label;
        } else if(source is F.Button) {
            var button=new Button {Style=(Style)window.FindResource("PageButton"),Tag=source};
            Element=Editor=button;
        } else if(source is F.CheckBox) {
            var check=new CheckBox {Style=(Style)window.FindResource("SwitchCheck"),Tag=source};
            check.Checked += (s,e)=>PushCheck(); check.Unchecked+=(s,e)=>PushCheck();
            Element=Editor=check;
        } else if(source is F.TextBox) {
            var old=(F.TextBox)source;
            var input=new TextBox {Style=(Style)window.FindResource("PageInput"), IsReadOnly=old.ReadOnly, AcceptsReturn=old.Multiline, TextWrapping=old.Multiline&&old.WordWrap?TextWrapping.Wrap:TextWrapping.NoWrap};
            if(old.Multiline) {
                input.MinHeight=Math.Max(130,source.Height); input.MaxHeight=Math.Max(150,source.Height+80);
                input.VerticalScrollBarVisibility=ScrollBarVisibility.Auto;
                input.HorizontalScrollBarVisibility=old.WordWrap?ScrollBarVisibility.Disabled:ScrollBarVisibility.Auto;
                input.FontFamily=new FontFamily("Consolas");input.FontSize=12;
            }
            Editor=input;
            passwordField=old.UseSystemPasswordChar;
            if(passwordField) {
                var mask=new PasswordBox {Style=(Style)window.FindResource("PagePassword")}; SecretEditor=mask;
                var overlay=new Grid();overlay.Children.Add(input);overlay.Children.Add(mask);Element=overlay;
                mask.PasswordChanged+=(s,e)=>{if(!pulling && old.UseSystemPasswordChar)old.Text=mask.Password;};
            } else if(old.Multiline && old.ReadOnly && source.Parent.Text=="Live log") {
                var logGrid=new Grid();logGrid.ColumnDefinitions.Add(new ColumnDefinition());logGrid.ColumnDefinitions.Add(new ColumnDefinition {Width=new GridLength(22)});
                logGrid.Children.Add(input);var rail=new CompanionLogRail(input);Grid.SetColumn(rail,1);logGrid.Children.Add(rail);Element=logGrid;
            } else Element=input;
            input.TextChanged+=(s,e)=>{if(!pulling&&!old.ReadOnly&&!old.UseSystemPasswordChar)old.Text=input.Text;};
            Name(input,FieldName(source));if(SecretEditor!=null)Name(SecretEditor,FieldName(source));
        } else if(source is F.ComboBox) {
            var combo=new ComboBox {Style=(Style)window.FindResource("PageCombo"), IsEditable=false};Element=Editor=combo;
            combo.SelectionChanged+=(s,e)=>{if(!pulling&&Source.Enabled)((F.ComboBox)Source).SelectedIndex=combo.SelectedIndex;};
            Name(combo,FieldName(source));
        } else if(source is F.ListBox) {
            var list=new ListBox {Style=(Style)window.FindResource("PageList"),Height=Math.Max(150,source.Height)};Element=Editor=list;
            list.SelectionChanged+=(s,e)=>{if(!pulling)((F.ListBox)Source).SelectedIndex=list.SelectedIndex;};
            Name(list,FieldName(source));
        } else throw new NotSupportedException("Unsupported page control: "+source.GetType().FullName);
    }
    private static string FieldName(F.Control source) {
        // Find the nearest label on the same row, or the immediately preceding label above.
        // Never use the value of a text field as an accessibility label.
        var labels=source.Parent.Controls.Cast<F.Control>().OfType<F.Label>();
        var label=labels.Where(l=>l.Left<source.Left&&Math.Abs(l.Top-source.Top)<=12).OrderByDescending(l=>l.Left).FirstOrDefault();
        if(label==null)label=labels.Where(l=>l.Top<source.Top&&l.Left<=source.Left+20).OrderByDescending(l=>l.Top).ThenByDescending(l=>l.Left).FirstOrDefault();
        return label==null?"Input":label.Text;
    }
    private void PushCheck() {
        if(pulling)return;
        ((F.CheckBox)Source).Checked=((CheckBox)Editor).IsChecked==true;
        refresh(); // especially password reveal: re-mask immediately when switched off
    }
    private static TextBlock Wrapped(string text) { return new TextBlock {Text=text,TextWrapping=TextWrapping.Wrap}; }
    private static void SyncItems(ItemsControl target, System.Collections.IList items) {
        bool same=target.Items.Count==items.Count;
        if(same)for(int i=0;i<items.Count;i++)if(!String.Equals(Convert.ToString(items[i]),Convert.ToString(target.Items[i]),StringComparison.Ordinal)){same=false;break;}
        if(!same){target.Items.Clear();foreach(var item in items)target.Items.Add(Convert.ToString(item));}
    }
    public void Pull() {
        pulling=true;
        try {
            Element.IsEnabled=Source.Enabled;
            if(Editor is TextBlock) {var l=(TextBlock)Editor;if(l.Text!=Source.Text)l.Text=Source.Text;}
            else if(Editor is Button) {var b=(Button)Editor;if(b.Content==null||((TextBlock)b.Content).Text!=Source.Text)b.Content=Wrapped(Source.Text);Name(b,Source.Text);}
            else if(Editor is CheckBox) {var c=(CheckBox)Editor;if(c.Content==null||((TextBlock)c.Content).Text!=Source.Text)c.Content=Wrapped(Source.Text);if(c.IsChecked!=((F.CheckBox)Source).Checked)c.IsChecked=((F.CheckBox)Source).Checked;Name(c,Source.Text);}
            else if(Editor is TextBox) {
                var input=(TextBox)Editor;var old=(F.TextBox)Source;
                if(passwordField && old.UseSystemPasswordChar) {
                    input.Visibility=Visibility.Collapsed;if(input.Text.Length!=0)input.Clear();
                    SecretEditor.Visibility=Visibility.Visible;if(SecretEditor.Password!=old.Text)SecretEditor.Password=old.Text;
                } else {
                    if(SecretEditor!=null){SecretEditor.Visibility=Visibility.Collapsed;if(SecretEditor.Password.Length!=0)SecretEditor.Clear();}
                    input.Visibility=Visibility.Visible;
                    if(input.Text!=old.Text){input.Text=old.Text;if(old.Multiline&&old.ReadOnly)input.ScrollToEnd();}
                }
            } else if(Editor is ComboBox) {
                var c=(ComboBox)Editor;var old=(F.ComboBox)Source;SyncItems(c,old.Items);if(c.SelectedIndex!=old.SelectedIndex)c.SelectedIndex=old.SelectedIndex;
            } else if(Editor is ListBox) {
                var l=(ListBox)Editor;var old=(F.ListBox)Source;SyncItems(l,old.Items);if(l.SelectedIndex!=old.SelectedIndex)l.SelectedIndex=old.SelectedIndex;
            }
        } finally {pulling=false;}
    }
}

// Contextual help; no connection to server actions or mutable configuration.
public static class CompanionHelpTip {
    public static void Apply(Window window, FrameworkElement element, string description) {
        if (element == null || String.IsNullOrWhiteSpace(description)) return;
        var text = new TextBlock { Text=description, TextWrapping=TextWrapping.Wrap, MaxWidth=340, FontSize=Math.Max(13,window.FontSize) };
        // Resolve brush from owning window explicitly: tooltip content lives in a popup.
        text.Foreground = (Brush)window.FindResource("TextBrush");
        var tip = new ToolTip { Content=text, Style=(Style)window.FindResource("HelpToolTip") };
        tip.Background=(Brush)window.FindResource("CardBg");
        tip.Foreground=(Brush)window.FindResource("TextBrush");
        tip.BorderBrush=(Brush)window.FindResource("AccentBrush");
        element.ToolTip=tip;
        ToolTipService.SetInitialShowDelay(element,450);
        ToolTipService.SetShowDuration(element,18000);
        ToolTipService.SetShowOnDisabled(element,true);
        System.Windows.Automation.AutomationProperties.SetHelpText(element,description);
    }
}

// Bounded log-preview markers, not persistent error history. Mouse and keyboard accessible.
public sealed class CompanionLogRail : Canvas {
    private readonly TextBox input;
    public CompanionLogRail(TextBox box) {
        input=box;ClipToBounds=true;Margin=new Thickness(3,0,0,0);SetResourceReference(BackgroundProperty,"ScrollTrack");
        ToolTip="Log preview markers: amber warnings, red errors. Select a marker to jump to its line.";
        input.TextChanged+=(s,e)=>Rebuild();SizeChanged+=(s,e)=>Rebuild();
    }
    private void Rebuild() {
        Children.Clear();if(ActualHeight<8 || String.IsNullOrEmpty(input.Text))return;
        var lines=input.Text.Split('\n');var marks=new Dictionary<int,int>();
        int lineCount=lines.Length;int buckets=Math.Max(1,Math.Min(100,(int)(ActualHeight/7)));
        var severe=new HashSet<int>();
        for(int i=0;i<lineCount;i++) {
            string line=lines[i];bool error=System.Text.RegularExpressions.Regex.IsMatch(line,@"(?i)\b(error|fatal)\s*:");
            bool warning=System.Text.RegularExpressions.Regex.IsMatch(line,@"(?i)\bwarning\s*:");if(!error&&!warning)continue;
            int bucket=Math.Min(buckets-1,i*buckets/Math.Max(1,lineCount));
            if(!marks.ContainsKey(bucket) || (error&&!severe.Contains(bucket)))marks[bucket]=i;
            if(error)severe.Add(bucket);
        }
        foreach(var mark in marks.OrderBy(x=>x.Key)) {
            int line=mark.Value;bool error=severe.Contains(mark.Key);var marker=new Button {Width=15,Height=7,MinHeight=0,MinWidth=0,Padding=new Thickness(0),Margin=new Thickness(0),BorderThickness=new Thickness(0),ToolTip=(error?"Error":"Warning")+" near preview line "+(line+1)};
            marker.SetResourceReference(Control.BackgroundProperty,error?"StatusRed":"StatusYellow");
            System.Windows.Automation.AutomationProperties.SetName(marker,(error?"Jump to error on line ":"Jump to warning on line ")+(line+1));
            marker.Click+=(s,e)=>{if(input.LineCount>0){input.ScrollToLine(Math.Min(line,input.LineCount-1));input.Focus();}};
            SetTop(marker,Math.Min(ActualHeight-7,mark.Key*(ActualHeight-7)/Math.Max(1,buckets-1)));SetLeft(marker,1);Children.Add(marker);
        }
    }
}
