unit DLT.T4bs6.Ormn;

/// <summary>Twin of run_v166_ORMN.ps1 (DTEST4B slice 6, 1.68): update-orm writes every unit through a temp file beside the target plus one replace (a hard link made to the unit before update-orm --apply keeps the OLD bytes, no *.tmp stays), and gen-orm fails (exit 3, "Unknown argument: flag") on a flag only other repo verbs take while update-orm keeps taking --overwrite-edited.</summary>
/// <remarks>Same 9 checks as the runner (one test per Check line). A repo with one table is built in the scratch folder from `repo init` + `repo backup` + a hand-edited backup text + `repo restore`; every engine call is a SPAWNED engine (DLT.T3s1.Common). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_ORMN.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6OrmnTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OrmnCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

function FieldRows(const pTable, pName, pVarType, pAsType, pPk: string): string;
begin
  Result:= '[DL_FIELDS_INFO ' + pTable + '|' + pName + ']'#10'VISIBLE=true'#10'TRIGGERED=false'#10'BG_COLOR=false'#10'FG_COLOR=false'#10'UNIQUE_FLAG=false'#10
    + 'FIELD_KIND=1'#10'PRIMARY_KEY=' + pPk + #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10'ISLOOKUP=false'#10'ISENUM=false'#10
    + 'VAR_TYPE=' + pVarType + #10'FIELD_AS_TYPE=' + pAsType + #10#10;
end;

procedure TDLT4bs6OrmnTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6ormn');
  try
    var Ansi: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@73df, magic-literal@73df -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check; REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
    try
      var Empty: string:= Fx.P('r.empty.dlrepo');
      var Bk: string:= Fx.P('r.empty.txt');
      TT3.Go(Fx, ['repo', 'init', '--repo', Empty]);
      TT3.Go(Fx, ['repo', 'backup', '--repo', Empty, '--output', Bk]);
      var Rows: string:= FieldRows('ORDERS', 'ID', 'Integer', 'AsInteger', 'true') + FieldRows('ORDERS', 'NOTE', 'string', 'AsString', 'false');
      var Sb: TStringBuilder:= TStringBuilder.Create;
      try
        for var L: string in TFile.ReadAllLines(Bk, TEncoding.UTF8) do
        begin
          var M: TMatch:= TRegEx.Match(L, '^#end DL_META (\d+)$');
          if L = '#end DL_FIELDS_INFO 0' then
            Sb.Append(Rows).Append('#end DL_FIELDS_INFO 2'#10)
          else if M.Success then
            Sb.Append('[DL_META schema_read_at_utc]'#10'META_VALUE=2026-12-02T00:00:00Z'#10#10'#end DL_META ' + IntToStr(StrToInt(M.Groups[1].Value) + 1) + #10)
          else
            Sb.Append(L).Append(#10);
        end;
        var Txt: string:= Sb.ToString;
        var Mm: TMatch:= TRegEx.Match(Txt, '(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)', [roSingleLine]);
        if Mm.Success then
          Txt:= Txt.Replace(Mm.Value, Mm.Groups[2].Value + Mm.Groups[1].Value);
        TFile.WriteAllBytes(Fx.P('r.txt'), TEncoding.UTF8.GetBytes(Txt));
      finally
        Sb.Free;
      end;
      var Rp: string:= Fx.P('r.dlrepo');
      TT3.Go(Fx, ['repo', 'restore', '--repo', Rp, '--in', Fx.P('r.txt')]);
      var O: string:= Fx.P('orm');
      TDirectory.CreateDirectory(O);
      var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'gen-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--apply', '--no-backup', '--no-manifest']);
      var UnitF: string:= TPath.Combine(O, 'uORDERS.PAS');
      FRec.Add('S0 gen-orm wrote the unit', (R.ExitCode = 0) and TFile.Exists(UnitF), R.Both);
      // N2: a stale region 3 in the unit, a hard link to it, update-orm --apply
      var Good: string:= TFile.ReadAllText(UnitF, Ansi);
      var Stale: string:= TRegEx.Replace(Good, '(?s)(\{\$REGION ''DB-RAD 3)(?: hash=[0-9a-f]{16})?(''\}\r\n).*?(\{\$ENDREGION ''DB-RAD 3''\})', '$1$2  // stale'#13#10'$3');
      TFile.WriteAllText(UnitF, Stale, Ansi);
      var Link: string:= TPath.Combine(O, 'uORDERS.link');
      Win32Check(CreateHardLink(PChar(Link), PChar(UnitF), nil));
      R:= TT3.Go(Fx, ['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--no-manifest', '--apply', '--overwrite-edited', 'all']);
      var Now: string:= TFile.ReadAllText(UnitF, Ansi);
      FRec.Add('N2a update-orm rewrote the unit (stale region gone)', (R.ExitCode = 0) and Stale.Contains('// stale') and not Now.Contains('// stale'), R.Both);
      FRec.Add('N2b the write went through a temp file + replace: the hard link still holds the old bytes', TFile.ReadAllText(Link, Ansi) = Stale, 'the unit was overwritten in place');
      FRec.Add('N2c no temp file stays beside the unit', Length(TDirectory.GetFiles(O, '*.tmp')) = 0);
      var O2: string:= Fx.P('o2');
      TDirectory.CreateDirectory(O2);
      // flags: one the verb never reads fails loudly, naming the flag; the verb that reads it keeps working
      R:= TT3.Go(Fx, ['repo', 'gen-orm', '--repo', Rp, '--code-dir', O2, '--table', 'ORDERS', '--overwrite-edited', 'all']);
      FRec.Add('F1 gen-orm --overwrite-edited: exit 3 and the message names the flag', (R.ExitCode = 3) and R.Both.Contains('Unknown argument: --overwrite-edited'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);  // dl:ok magic-literal@db82 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
      R:= TT3.Go(Fx, ['repo', 'gen-orm', '--repo', Rp, '--code-dir', O2, '--table', 'ORDERS', '--backup-dir', Fx.Work]);
      FRec.Add('F2 gen-orm --backup-dir (a repo backup flag): exit 3 and the message names the flag', (R.ExitCode = 3) and R.Both.Contains('Unknown argument: --backup-dir'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);  // dl:ok magic-literal@7d9f -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
      R:= TT3.Go(Fx, ['repo', 'gen-orm', '--repo', Rp, '--code-dir', O2, '--table', 'ORDERS', '--bogus']);
      FRec.Add('F3 gen-orm --bogus (known before this change): exit 3', (R.ExitCode = 3) and R.Both.Contains('Unknown argument: --bogus'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);  // dl:ok magic-literal@2de6 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number, count or literal copied from the runner check
      R:= TT3.Go(Fx, ['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--overwrite-edited', 'all']);
      FRec.Add('F4 control: update-orm still takes --overwrite-edited', (R.ExitCode = 0) and not R.Both.Contains('Unknown argument'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
      R:= TT3.Go(Fx, ['repo', 'gen-orm', '--repo', Rp, '--code-dir', O2, '--table', 'ORDERS', '--no-backup', '--no-manifest', '--save-form', 'current']);
      FRec.Add('F5 control: gen-orm still takes its own flags (--no-backup --no-manifest --save-form), dry run exit 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    finally
      Ansi.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs6OrmnTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6OrmnTest.T1OrmnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmnCheck', ['S0 gen-orm wrote the unit',
    'N2a update-orm rewrote the unit (stale region gone)',
    'N2b the write went through a temp file + replace: the hard link still holds the old bytes',
    'N2c no temp file stays beside the unit',
    'F1 gen-orm --overwrite-edited: exit 3 and the message names the flag',
    'F2 gen-orm --backup-dir (a repo backup flag): exit 3 and the message names the flag',
    'F3 gen-orm --bogus (known before this change): exit 3',
    'F4 control: update-orm still takes --overwrite-edited',
    'F5 control: gen-orm still takes its own flags (--no-backup --no-manifest --save-form), dry run exit 0']);
  TDUnitX.RegisterTestFixture(TDLT4bs6OrmnTest);

end.
