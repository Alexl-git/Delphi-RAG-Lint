unit DLT.T4fs19.Ormt2e;

/// <summary>Twin of run_v166_ORMT2E.ps1 (1.66 ORMT2-E, ORM redo T3 for update-orm): a numbered region WITHOUT a hash (every legacy TableTools / pre-1.55 unit) whose body holds a line no generator form writes is hand code -- update-orm keeps it and lists "REFUSED region N, hand code in a region without a hash"; old generator output (the OrmLegacyForm forms and the named TableTools line forms) is no hand code.</summary>
/// <remarks>Twin of run_v166_ORMT2E.ps1. Same script, same engine calls: a repository with one table ORDERS (ID key, NAME) is made through the product's own text format (repo init, repo backup, the backup rewritten with two DL_FIELDS_INFO rows and a DL_META schema_read_at_utc row, repo restore), gen-orm writes uORDERS.PAS, its region hashes are stripped (= a legacy unit), and update-orm runs on copies of it. Checks E0, E1a, E1b, E2, E3, E4, E5, E6 as the runner (1:1), plus the runner's "runner" arm: the runner records Check 'runner' only when its script throws, the twin records it as passed when no step threw and as failed with the exception text otherwise. Every engine call is a spawned engine (DLTESTER_ENGINE_EXE) with stdin NUL (the runner pipes an empty string), in a scratch folder. Category T4fs19.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_ORMT2E.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs19')]
  TDLT4fs19Ormt2eTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One case per Check of the runner.</summary>
    /// <param name="pId">The runner's Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S19Ormt2eCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  HAND = '    fNAME := ''hand default'';  // set by hand' + #13#10;
  DOC_BLOCK = #13#10 + '      {$REGION ''Documentation''}' + #13#10 + '      /// <summary>' + #13#10 + '      /// Summary here' + #13#10 +
    '      /// </summary>' + #13#10 + '      /// <remarks>' + #13#10 + '      /// Remarks here' + #13#10 + '      /// </remarks>' + #13#10 +
    '      {$ENDREGION}' + #13#10;

/// <summary>The unit as a pre-1.55 generator left it: every ' hash=&lt;16 hex&gt;' of a DB-RAD start marker removed.</summary>
function Unhash(const pText: string): string;
begin
  Result:= TRegEx.Replace(pText, '(\{\$REGION ''DB-RAD [^'' ]+) hash=[0-9a-f]{16}''\}', '$1''}');
end;

/// <summary>The body of region pId (empty when there is none).</summary>
function BodyOf(const pText, pId: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '\{\$REGION ''DB-RAD ' + pId + '(?: hash=[0-9a-f]{16})?''\}(.*?)\{\$ENDREGION ''DB-RAD ' + pId + '''\}', [roSingleLine]);
  Result:= (if M.Success then M.Groups[1].Value else '');
end;

/// <summary>The start marker of region pId (empty when there is none).</summary>
function Marker(const pText, pId: string): string;
begin
  var M: TMatch:= TRegEx.Match(pText, '\{\$REGION ''DB-RAD ' + pId + '(?: hash=[0-9a-f]{16})?''\}');
  Result:= (if M.Success then M.Value else '');
end;

/// <summary>pText with the body of region pId replaced (markers kept).</summary>
function SetBody(const pText, pId, pBody: string): string;
begin
  Result:= '';
  var Pos: Integer:= 0;
  for var M: TMatch in TRegEx.Matches(pText,
    '(\{\$REGION ''DB-RAD ' + pId + '(?: hash=[0-9a-f]{16})?''\})(.*?)(\{\$ENDREGION ''DB-RAD ' + pId + '''\})', [roSingleLine]) do
  begin
    Result:= Result + pText.Substring(Pos, M.Index - 1 - Pos) + M.Groups[1].Value + pBody + M.Groups[3].Value;
    Pos:= M.Index - 1 + M.Length;
  end;
  Result:= Result + pText.Substring(Pos);
end;

/// <summary>The DL_FIELDS_INFO rows of one ORDERS field, as the runner's FieldRows.</summary>
function FieldRows(const pName, pPk, pAs, pVar: string; pSize: Integer): TArray<string>;
begin
  Result:= ['[DL_FIELDS_INFO ORDERS|' + pName + ']', 'DISPLAY_LABEL=' + pName, 'VISIBLE=true', 'TRIGGERED=false', 'DISPLAY_WIDTH=10',
    'FIELD_AS_TYPE=' + pAs, 'VAR_TYPE=' + pVar, 'BG_COLOR=false', 'FG_COLOR=false', 'DEFAULTVAL=', 'FIELD_SIZE=' + IntToStr(pSize), 'STRING_SIZE=0',
    'NULL_FLAG=0', 'UNIQUE_FLAG=false', 'FIELD_KIND=1', 'PRIMARY_KEY=' + pPk, 'CUSTOM_TYPE=false', 'ISCALCULATED=false',
    'ISLOOKUP=false', 'ISENUM=false', ''];
end;

procedure TDLT4fs19Ormt2eTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs19-ormt2e');
  var Ansi: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@73df, magic-literal@73df -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
  try
    try
      var Exe: string:= TT3.Exe;
      var Work: string:= Fx.Work;
      var Run: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
        begin
          Result:= TDLProcess.Run(Exe, pArgs, Work);
        end;
      var ReadText: TFunc<string, string>:= function(pFile: string): string
        begin
          Result:= TFile.ReadAllText(pFile, Ansi);
        end;
      // a repository with one table ORDERS (ID key, NAME), made through the product's own text format
      var Empty: string:= TPath.Combine(Work, 'r.empty.dlrepo');
      var Bk: string:= TPath.Combine(Work, 'r.txt');
      Run(['repo', 'init', '--repo', Empty]);
      Run(['repo', 'backup', '--repo', Empty, '--output', Bk]);
      var Fields: TArray<string>:= FieldRows('ID', 'true', 'AsLargeInt', 'Int64', 8) + FieldRows('NAME', 'false', 'AsString', 'string', 40);  // dl:ok large-magic-number@a855 -- REVIEWED 2026-12-09 DTEST4F: expected value or timeout copied from the runner check
      var Rows: TStringList:= TStringList.Create;
      try
        for var L: string in TFile.ReadAllLines(Bk) do
        begin
          var M: TMatch:= TRegEx.Match(L, '^#end DL_META (\d+)$', [roIgnoreCase]);
          if TRegEx.IsMatch(L, '^#end DL_FIELDS_INFO 0$', [roIgnoreCase]) then
          begin
            Rows.AddStrings(Fields);
            Rows.Add('#end DL_FIELDS_INFO 2');
          end
          else if M.Success then
          begin
            Rows.Add('[DL_META schema_read_at_utc]');
            Rows.Add('META_VALUE=2026-11-23T00:00:00Z');
            Rows.Add('');
            Rows.Add('#end DL_META ' + IntToStr(StrToInt(M.Groups[1].Value) + 1));
          end
          else
            Rows.Add(L);
        end;
        var Txt: string:= string.Join(#10, Rows.ToStringArray) + #10;
        var Sw: TMatch:= TRegEx.Match(Txt, '(\[DL_META schema_version\].*?' + #10 + #10 + ')(\[DL_META schema_read_at_utc\].*?' + #10 + #10 + ')', [roSingleLine]);
        if Sw.Success then
          Txt:= Txt.Replace(Sw.Value, Sw.Groups[2].Value + Sw.Groups[1].Value);
        TFile.WriteAllText(Bk, Txt, TUTF8Encoding.Create(False));
      finally
        Rows.Free;
      end;
      var Rp: string:= TPath.Combine(Work, 'r.dlrepo');
      var R: TDLProcResult:= Run(['repo', 'restore', '--repo', Rp, '--in', Bk]);
      if R.ExitCode <> 0 then
        raise EInvalidOpException.Create('restore failed: ' + R.Both);
      var Fresh: string:= TPath.Combine(Work, 'fresh');
      TDirectory.CreateDirectory(Fresh);
      var R1: TDLProcResult:= Run(['repo', 'gen-orm', '--repo', Rp, '--code-dir', Fresh, '--table', 'ORDERS', '--apply', '--no-backup']);
      var Uf: string:= TPath.Combine(Fresh, 'uORDERS.PAS');
      var Gen: string:= ReadText(Uf);
      var Legacy: string:= Unhash(Gen);
      FRec.Add('E0 fixture: gen-orm wrote uORDERS.PAS; the legacy copy has no hash on any DB-RAD marker',
        (R1.ExitCode = 0) and Gen.Contains('''DB-RAD 3 hash=') and not Legacy.Contains(' hash=') and Legacy.Contains('{$REGION ''DB-RAD 3''}'), R1.Both);

      var CaseOf: TFunc<string, string, string>:= function(pName, pText: string): string
        begin
          Result:= TPath.Combine(Work, pName);
          TDirectory.CreateDirectory(Result);
          for var N: string in ['iORDERS.PAS', 'uORDERS.PAS'] do
            TFile.Copy(TPath.Combine(Fresh, N), TPath.Combine(Result, N));
          TFile.WriteAllText(TPath.Combine(Result, 'uORDERS.PAS'), pText, Ansi);
        end;
      var Upd: TFunc<string, TArray<string>, TDLProcResult>:= function(pDir: string; pMore: TArray<string>): TDLProcResult
        begin
          Result:= Run(['repo', 'update-orm', '--repo', Rp, '--code-dir', pDir, '--table', 'ORDERS', '--no-backup'] + pMore);
        end;

      // E1 positive control: a hand line in an unhashed region
      var B3: string:= BodyOf(Legacy, '3');
      var D: string:= CaseOf('e1', SetBody(Legacy, '3', B3 + HAND));
      R:= Upd(D, []);
      FRec.Add('E1a dry run: REFUSED region 3, hand code in a region without a hash, the hand line named', (R.ExitCode = 0) and
        TRegEx.IsMatch(R.Both, 'uORDERS\.PAS: REFUSED region 3, hand code in a region without a hash \(1 line\(s\) no generator form writes, the first: fNAME := ''hand default'';', [roIgnoreCase]), R.Both);
      { 2.6: 4 = done, a region was kept; the label is the ported one }
      R:= Upd(D, ['--apply']);
      var T: string:= ReadText(TPath.Combine(D, 'uORDERS.PAS'));
      FRec.Add('E1b --apply (exit 1: a refused apply, as for a hand-edited region) keeps the hand line, region 3 stays unhashed', (R.ExitCode = 4) and T.Contains('''hand default''') and
        SameText(Marker(T, '3'), '{$REGION ''DB-RAD 3''}'), 'code=' + IntToStr(R.ExitCode) + ' hand=' + BoolToStr(T.Contains('''hand default'''), True) + ' marker=' + Marker(T, '3'));

      // E2 legacy forms only: case, tail comment
      var B4: string:= BodyOf(Legacy, '4');
      var E2: string:= SetBody(Legacy, '4', B4.Replace('Self.fNAME', 'self.fname').Replace('LSource.ID ', 'lsource.id '));
      D:= CaseOf('e2', E2);
      R:= Upd(D, ['--apply']);
      T:= ReadText(TPath.Combine(D, 'uORDERS.PAS'));
      FRec.Add('E2 legacy forms only (identifier case): regenerated, no REFUSED, hash written', (E2 <> Legacy) and (R.ExitCode = 0) and
        not TRegEx.IsMatch(R.Both, 'REFUSED', [roIgnoreCase]) and TRegEx.IsMatch(Marker(T, '4'), ' hash=[0-9a-f]{16}', [roIgnoreCase]), R.Both);

      // E3 the TableTools spellings
      var Tt: string:= SetBody(Legacy, '4', #13#10 + '      fID  := ID;' + #13#10 + '      fNAME:= NAME;' + #13#10 + '      ');
      Tt:= SetBody(Tt, '6', #13#10 + '      ID  := fID;' + #13#10 + '      NAME:= fNAME;' + #13#10 + '      ');
      Tt:= SetBody(Tt, '10', #13#10 + '  result:= result and AStream.WriteB(fID  );' + #13#10 + '  result:= result and AStream.WriteB(fNAME);' + #13#10 + '  ');
      Tt:= SetBody(Tt, '11', #13#10 + '  result:= result and AStream.read(fID  );' + #13#10 + '  result:= result and AStream.read(fNAME);' + #13#10 + '  ');
      Tt:= SetBody(Tt, '3', #13#10 + '  fID:= 0;' + #13#10 + '  ');
      Tt:= SetBody(Tt, '2', DOC_BLOCK + '      property ID : Int64 read GetID write SetID;' + DOC_BLOCK + '      property NAME : string read GetNAME write SetNAME;' + #13#10 + '      ');
      D:= CaseOf('e3', Tt);
      R:= Upd(D, []);
      FRec.Add('E3 TableTools spellings of regions 2 / 3 / 4 / 6 / 10 / 11: no REFUSED', (R.ExitCode = 0) and not TRegEx.IsMatch(R.Both, 'REFUSED', [roIgnoreCase]) and
        TRegEx.IsMatch(R.Both, 'region 4: ', [roIgnoreCase]), R.Both);

      // E4 --overwrite-edited
      D:= CaseOf('e4', SetBody(Legacy, '3', B3 + HAND));
      R:= Upd(D, ['--apply', '--overwrite-edited', '3']);
      T:= ReadText(TPath.Combine(D, 'uORDERS.PAS'));
      FRec.Add('E4 --overwrite-edited 3 overwrites the hand-code region', (R.ExitCode = 0) and not T.Contains('''hand default''') and
        TRegEx.IsMatch(Marker(T, '3'), ' hash=[0-9a-f]{16}', [roIgnoreCase]) and not TRegEx.IsMatch(R.Both, 'REFUSED region 3', [roIgnoreCase]), R.Both);

      // E5 a hashed region keeps the hash rule's line
      D:= CaseOf('e5', SetBody(Gen, '3', BodyOf(Gen, '3') + HAND));
      R:= Upd(D, []);
      FRec.Add('E5 a hand line in a hashed region: the hash rule''s hand-edited line', (R.ExitCode = 0) and
        TRegEx.IsMatch(R.Both, 'REFUSED region 3, hand-edited \(its body does not match the hash', [roIgnoreCase]) and not TRegEx.IsMatch(R.Both, 'without a hash', [roIgnoreCase]), R.Both);

      // E6 negative control: a changed string literal
      D:= CaseOf('e6', SetBody(Legacy, '3', B3.Replace('fNAME                     := '''';', 'fNAME                     := ''x'';')));
      R:= Upd(D, []);
      FRec.Add('E6 a changed string literal in an unhashed region is hand code', BodyOf(ReadText(TPath.Combine(D, 'uORDERS.PAS')), '3').Contains('''x''') and
        TRegEx.IsMatch(R.Both, 'REFUSED region 3, hand code in a region without a hash', [roIgnoreCase]), R.Both);
      FRec.Add('runner', True);
    except
      on E: Exception do
        FRec.Add('runner', False, E.Message);
    end;
  finally
    Ansi.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs19Ormt2eTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs19Ormt2eTest.T1S19Ormt2eCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S19Ormt2eCheck', [
    'E0 fixture: gen-orm wrote uORDERS.PAS; the legacy copy has no hash on any DB-RAD marker',
    'E1a dry run: REFUSED region 3, hand code in a region without a hash, the hand line named',
    'E1b --apply (exit 1: a refused apply, as for a hand-edited region) keeps the hand line, region 3 stays unhashed',
    'E2 legacy forms only (identifier case): regenerated, no REFUSED, hash written',
    'E3 TableTools spellings of regions 2 / 3 / 4 / 6 / 10 / 11: no REFUSED',
    'E4 --overwrite-edited 3 overwrites the hand-code region',
    'E5 a hand line in a hashed region: the hash rule''s hand-edited line',
    'E6 a changed string literal in an unhashed region is hand code',
    'runner']);
  TDUnitX.RegisterTestFixture(TDLT4fs19Ormt2eTest);

end.
