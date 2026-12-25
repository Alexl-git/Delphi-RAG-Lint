unit DLT.T2i1.UpdOrm;

/// <summary>`repo update-orm` and the regions it does not know: a region named DB-RAD n / DLFR n whose id update-orm does not generate (DB-RAD 99) is hand code, kept byte for byte, while the known regions are updated; a unit whose markers cannot be trusted is REFUSED (exit 1 on --apply, the other units are still written; a dry run lists REFUSED and exits 0); every numbered region carries the hash of its generated body, a hand-edited region is kept (REFUSED region, exit 1) unless --overwrite-edited names it, and the region comparison and the hash ignore ALL whitespace.</summary>
/// <remarks>Twin of tests\autotest\run_v155_UPDORM.ps1 (17 tests, same expectations). The engine runs in-process with stdin = NUL, which is also the runner's U7b case (`&lt; NUL`: no question is asked, the answer is end-of-file). The runs happen once, in the fixture set-up; category t2i1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v155_UPDORM.ps1 twin.</summary>
  [TestFixture]
  [Category('t2i1')]
  TDLT2i1UpdOrmTest = class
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
    procedure I1UpdOrmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Engine,
  DLT.T2i1.Common;

const
  Ansi1252 = 1252;
  MinDifferingLines = 2;
  Field: array[0..12] of string = ('[DL_FIELDS_INFO ORDERS|AAA]', 'VISIBLE=true', 'TRIGGERED=false', 'BG_COLOR=false', 'FG_COLOR=false',
    'UNIQUE_FLAG=false', 'FIELD_KIND=1', 'PRIMARY_KEY=false', 'CUSTOM_TYPE=false', 'ISCALCULATED=false', 'ISLOOKUP=false', 'ISENUM=false', '');
  Hand = '    {$REGION ''DB-RAD 99''}'#13#10'    // hand code TableTools would have emptied'#13#10'    procedure Mine;'#13#10'    {$ENDREGION ''DB-RAD 99''}'#13#10;

function ReadAnsi(const pPath: string): string;
begin
  var E: TEncoding:= TEncoding.GetEncoding(Ansi1252);
  try
    Result:= TFile.ReadAllText(pPath, E);
  finally
    E.Free;
  end;
end;

procedure WriteAnsi(const pPath, pText: string);
begin
  var E: TEncoding:= TEncoding.GetEncoding(Ansi1252);
  try
    TFile.WriteAllText(pPath, pText, E);
  finally
    E.Free;
  end;
end;

function Same(const pPath: string; const pBytes: TBytes): Boolean;
begin
  Result:= C4SameBytes(TFile.ReadAllBytes(pPath), pBytes);
end;

/// <summary>The text with the body of region 2 and the hash of its start marker removed (the marker lines stay).</summary>
function Outside2(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(?s)(\{\$REGION ''DB-RAD 2)(?: hash=[0-9a-f]{16})?(''\}\r\n).*?\r\n( *\{\$ENDREGION ''DB-RAD 2''\})', '$1$2$3');
end;

type
  /// <summary>Match evaluator of Reformat2 (a method: TMatchEvaluator is "of object").</summary>
  TReformatter = class
  public
    /// <summary>Reformats the body group of one region match.</summary>
    /// <param name="pM">The match: marker, body, end marker.</param>
    /// <returns>The marker, the reformatted body and the end marker.</returns>
    function Eval(const pM: TMatch): string;
  end;

function TReformatter.Eval(const pM: TMatch): string;
begin
  var Lines: TArray<string>:= pM.Groups[2].Value.Split([#13#10]);
  for var N: Integer:= 0 to High(Lines) do
    Lines[N]:= TRegEx.Replace(Lines[N], '^ {4}', #9) + '  ';
  Result:= pM.Groups[1].Value + string.Join(#13#10#13#10, Lines) + pM.Groups[3].Value;
end;

/// <summary>Region 2 reformatted: indentation as tabs, a blank line after every line, trailing blanks (whitespace only).</summary>
function Reformat2(const pText: string): string;
begin
  var Ev: TReformatter:= TReformatter.Create;
  try
    Result:= TRegEx.Replace(pText, '(?s)(\{\$REGION ''DB-RAD 2[^'']*''\}\r\n)(.*?)(\r\n *\{\$ENDREGION ''DB-RAD 2''\})', Ev.Eval);
  finally
    Ev.Free;
  end;
end;

function StripHash(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, ' hash=[0-9a-f]{16}', '');
end;

procedure TDLT2i1UpdOrmTest.SetupFixture;  // dl:ok cyclomatic-complexity@0e14 -- REVIEWED 2026-12-03 DTEST2i: the runner is one linear script; one recorded check per step, no shared branching
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2iupdorm');
  try
    // a repository with one data field, made through the product's own text format
    var Empty: string:= Fx.P('r.empty.dlrepo');
    var Bk: string:= Fx.P('r.txt');
    Fx.Run(['repo', 'init', '--repo', Empty]);
    Fx.Run(['repo', 'backup', '--repo', Empty, '--output', Bk]);
    var Sb: TStringBuilder:= TStringBuilder.Create;
    try
      for var L: string in TFile.ReadAllLines(Bk) do
        if L = '#end DL_FIELDS_INFO 0' then
        begin
          for var F: string in Field do
            Sb.Append(F).Append(#10);
          Sb.Append('#end DL_FIELDS_INFO 1').Append(#10);
        end
        else if TRegEx.IsMatch(L, '^#end DL_META \d+$') then
        begin
          Sb.Append('[DL_META schema_read_at_utc]'#10'META_VALUE=2026-11-23T00:00:00Z'#10#10);
          Sb.Append('#end DL_META ').Append(StrToInt(L.Substring(Length('#end DL_META '))) + 1).Append(#10);
        end
        else
          Sb.Append(L).Append(#10);
      var Txt: string:= Sb.ToString;
      var M: TMatch:= TRegEx.Match(Txt, '(?s)(\[DL_META schema_version\].*?\n\n)(\[DL_META schema_read_at_utc\].*?\n\n)');
      if M.Success then
        Txt:= Txt.Replace(M.Value, M.Groups[2].Value + M.Groups[1].Value);
      TFile.WriteAllText(Bk, Txt, TEncoding.ASCII);
    finally
      Sb.Free;
    end;
    var Rp: string:= Fx.P('r.dlrepo');
    var Restore: TC4Res:= Fx.Run(['repo', 'restore', '--repo', Rp, '--in', Bk]);
    if Restore.Code <> 0 then
      raise EInvalidOpException.Create('restore failed: ' + Restore.Out);
    var O: string:= Fx.P('orm');
    TDirectory.CreateDirectory(O);
    var Iu: string:= TPath.Combine(O, 'iORDERS.PAS');
    var Uu: string:= TPath.Combine(O, 'uORDERS.PAS');
    var Iold: string:= 'unit iORDERS;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  ImcORDERS = interface'#13#10'    [''{7C0D8F0B-3B8C-4F3B-9D36-6B1C0B1F5A11}'']'#13#10 +
      '    {$REGION ''DB-RAD 2''}'#13#10'    /// <summary>'#13#10'    /// Summary here'#13#10'    /// </summary>'#13#10'    {$ENDREGION ''DB-RAD 2''}'#13#10 + Hand + '  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
    WriteAnsi(Iu, Iold);
    var Run1: TDLRunResult:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply'], Fx.Work);
    var R: string:= TT2i.Lf(Run1.Both);
    var Code: Integer:= Run1.ExitCode;
    var Inew: string:= ReadAnsi(Iu);
    FRec.Add('U1', (Code = 0) and not C4Rx(R, 'REFUSED') and C4Rx(R, '1 changed') and Inew.Contains(Hand) and (Inew <> Iold) and (Outside2(Inew) = Outside2(Iold)) and not Inew.Contains('Summary here'), R);  // dl:ok boolean-expression-complexity@ecca -- REVIEWED 2026-12-03 DTEST2i: the check mirrors the runner
    var H: TBytes:= TFile.ReadAllBytes(Iu);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U2', (Run1.ExitCode = 0) and C4Rx(R, '1 unchanged') and Same(Iu, H), R);
    FRec.Add('U6', TRegEx.IsMatch(Inew, '\{\$REGION ''DB-RAD 2 hash=[0-9a-f]{16}''\}'), Inew);
    var Edited: string:= TRegEx.Replace(Inew, '(?m)^(    procedure SetAAA.*)$', '$1 // mine');
    WriteAnsi(Iu, Edited);
    H:= TFile.ReadAllBytes(Iu);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    { 2.6: update-orm ends with 4 when it kept a region, 5 when it left a unit unchanged; the ported labels (PARITY.tsv) still say exit 1 }
    FRec.Add('U7', (Run1.ExitCode = 4) and C4Rx(R, 'iORDERS\.PAS: REFUSED region 2, hand-edited') and Same(Iu, H) and (Edited <> Inew), R);
    FRec.Add('U7b', (Run1.ExitCode = 4) and not C4Rx(R, 'Overwrite it with the generated code') and Same(Iu, H), 'stdin = NUL: ' + R);
    for var W: string in ['2', 'all'] do
    begin
      WriteAnsi(Iu, Edited);
      Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply', '--overwrite-edited', W], Fx.Work);
      R:= TT2i.Lf(Run1.Both);
      FRec.Add('U8:' + W, (Run1.ExitCode = 0) and not C4Rx(R, 'REFUSED') and (ReadAnsi(Iu) = Inew), R);
    end;
    WriteAnsi(Iu, Edited);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply', '--overwrite-edited', '5'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U9', (Run1.ExitCode = 4) and C4Rx(R, 'REFUSED region 2') and (ReadAnsi(Iu) = Edited), R);
    WriteAnsi(Iu, Iold);
    WriteAnsi(Uu, 'unit uORDERS;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'  {$REGION ''DB-RAD 4''}'#13#10'  hand code with no end marker'#13#10#13#10'end.'#13#10);
    var Hu: TBytes:= TFile.ReadAllBytes(Uu);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    { 2.6: the i unit has a changed column (AAA) and its u unit cannot be read, so the i unit is left unchanged too (the label is the
      ported one); that another TABLE is still written: area v260ormwhole26 }
    FRec.Add('U3', (Run1.ExitCode = 5) and C4Rx(R, 'the unit set of table ORDERS is left unchanged') and C4Rx(R, 'skipped .*uORDERS\.PAS: REFUSED.*without an end marker: DB-RAD 4') and Same(Uu, Hu) and (ReadAnsi(Iu) = Iold) and C4Rx(R, '0 written'), R);  // dl:ok boolean-expression-complexity@c401 -- REVIEWED 2026-12-24 SELFLZ26: one check of the twin with its four expected texts
    WriteAnsi(Iu, Iold);
    var Hi: TBytes:= TFile.ReadAllBytes(Iu);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U4', (Run1.ExitCode = 0) and C4Rx(R, 'REFUSED') and Same(Iu, Hi) and Same(Uu, Hu), R);
    TFile.Delete(Uu);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U5', (Run1.ExitCode = 0) and not C4Rx(R, 'REFUSED') and C4Rx(R, '1 changed'), R);
    var Lm: TMatch:= TRegEx.Match(R, '(?m)^  region 2: (\d+) line\(s\) of the body differ\r?$');
    FRec.Add('U10', Lm.Success and (StrToInt(Lm.Groups[1].Value) >= MinDifferingLines), R);
    WriteAnsi(Iu, StripHash(Inew));
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U11', (Run1.ExitCode = 0) and C4Rx(R, '1 changed') and not C4Rx(R, '(?m)^  region '), R);
    var Fmt: string:= Reformat2(Inew);
    WriteAnsi(Iu, Fmt);
    H:= TFile.ReadAllBytes(Iu);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U12a', (Fmt <> Inew) and (Run1.ExitCode = 0) and C4Rx(R, '1 unchanged') and not C4Rx(R, '(?m)^  region ') and not C4Rx(R, 'REFUSED'), R);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U12b', (Run1.ExitCode = 0) and not C4Rx(R, 'REFUSED') and Same(Iu, H), R);
    var Legacy: string:= StripHash(Fmt);
    WriteAnsi(Iu, Legacy);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    FRec.Add('U13a', (Run1.ExitCode = 0) and C4Rx(R, '1 changed') and not C4Rx(R, '(?m)^  region '), R);
    Run1:= TDLEngine.Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', O, '--table', 'ORDERS', '--no-backup', '--apply'], Fx.Work);
    R:= TT2i.Lf(Run1.Both);
    var After: string:= ReadAnsi(Iu);
    FRec.Add('U13b', (Run1.ExitCode = 0) and TRegEx.IsMatch(After, 'REGION ''DB-RAD 2 hash=[0-9a-f]{16}''') and (StripHash(After) = Legacy) and (After = Fmt), R);
  finally
    Fx.Free;
  end;
end;

procedure TDLT2i1UpdOrmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2i1UpdOrmTest.I1UpdOrmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('I1UpdOrmCheck', ['U1', 'U2', 'U6', 'U7', 'U7b', 'U8:2', 'U8:all', 'U9', 'U3', 'U4', 'U5', 'U10', 'U11', 'U12a', 'U12b', 'U13a', 'U13b']);
  TDUnitX.RegisterTestFixture(TDLT2i1UpdOrmTest);

end.
