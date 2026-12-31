unit DLT.T4e10.V167Tt1;

/// <summary>Twin of run_v167_TT1.ps1: lane TT-1 (1.67), fields of datasets with no Firebird table get a DATASET HOME in the field repository (schema 11, DL_DATASET_HOMES, TABLE_NAME '@Form.Dataset'), plus part B (every other stated property of a data field goes to FIELD_PROPS). Fixture tests\fixtures\tt-r1 copied into scratch folders; checks T1-T13 and B1-B3 on `repo read-dfm / write-dfm / gen-calc / gen-orm / gen-dataservice / gen-const / alter-table / migrate / backup / restore / check`.</summary>
/// <remarks>ENGDCC: T6b (DfmLoadCheck.exe, dcc64) and T7b (the form with the generated region, dcc64) compile through TT4e10.GatedBat (one TT4eDcc.Slot each); rsvars missing -> those two pass as SKIP. The runner's -SkipCompile switch is not twinned. 30 checks -> 30 tests. Category t4e10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_TT1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e10')]
  TDLT4e10V167Tt1Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e10Tt1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  DLT.T4e.Dcc,
  DLT.T4e10.Common,
  DLT.T4e10.Tt;

const
  CASE_IDS: array[0..29] of string = ('T1a', 'T1b', 'T1c', 'T2a', 'T2b', 'T3', 'T11', 'T12a', 'T12b', 'B1', 'B2', 'B3', 'T1d', 'T13a',
    'T5a', 'T5b', 'T4a', 'T4b', 'T4c', 'T6a', 'T6b', 'T7a', 'T7b', 'T8a', 'T8b', 'T8c', 'T8d', 'T9a', 'T9b', 'T13b');
  LONG_HOME = '@frmTt1AVeryLongFormNameForTheHomeLengthTest.memAnotherQuiteLongDatasetName';
  KNOWN_FINDING = 'ERROR lookup-incomplete @frmTt1.memY.UNITNAME: lookup wiring needs DESTTABLE and DESTVALUE (missing: DESTTABLE)';

function Ids: TArray<string>;
begin
  Result:= [];
  for var S: string in CASE_IDS do
    Result:= Result + [S];
end;

procedure TDLT4e10V167Tt1Test.SetupFixture;  // dl:ok cyclomatic-complexity@c27c -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e10Fx:= TT4e10Fx.Create('t4e10tt1');
  var Mine: TArray<string>:= Ids;
  var Sw: string:= '';
  try
    try
      var Forms: TFunc<string, string>:=
        function(pName: string): string
        begin
          Fx.CopyFixture('tests\fixtures\tt-r1', pName);
          Result:= Fx.P(pName);
        end;
      var NewRepo: TFunc<string, string, string>:=
        function(pDir, pName: string): string
        begin
          Result:= TPath.Combine(pDir, pName + '.dlrepo');
          TTt.Eng(Fx, ['repo', 'init', '--repo', Result]);
        end;
      var ReadDfm: TTtRead:=
        function(const pRepo, pDfms: string; const pMore: array of string): TTtRes
        begin
          Result:= TTt.Eng(Fx, TTt.Cat(['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfms, '--direction', 'dfm-to-repo'], pMore));
        end;
      var Backup: TFunc<string, string>:=
        function(pRepo: string): string
        begin
          var F: string:= Fx.P('bk-' + TGUID.NewGuid.ToString.Substring(1, 8) + '.txt');  // dl:ok magic-literal@601b -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
          TTt.Eng(Fx, ['repo', 'backup', '--repo', pRepo, '--output', F]);
          Result:= TTt.Txt(F);
        end;
      var Has: TFunc<TTtRes, string, Boolean>:=
        function(pR: TTtRes; pText: string): Boolean
        begin
          Result:= pR.Out.Contains(pText);
        end;
      var Compiles: Boolean:= TT4eDcc.Available;
      var F1: string:= Forms('f1');
      var Dfm: string:= TPath.Combine(F1, 'uTt1.dfm');
      var LongDfm: string:= TPath.Combine(F1, 'uTt1Long.dfm');
      var X: string:= NewRepo(F1, 'x');
      var R: TTtRes:= ReadDfm(X, Dfm + ';' + LongDfm, []);
      var Kinds: string:= '';
      for var N: string in ['NAME', 'TOTAL', 'UNITNAME', 'DOUBLED', 'SUMQ'] do
      begin
        var L: string:= TTt.Line(R.Out, 'insert DL_FIELDS_INFO @frmTt1.memX|' + N + ':');
        var M: TMatch:= TRegEx.Match(L, 'FIELD_KIND=(\d)');
        Kinds:= Kinds + (if Kinds = '' then '' else ',') + (if M.Success then M.Groups[1].Value else '-');
      end;
      FRec.Add('T1a', Has(R, 'dataset uTt1.dfm memX (TFDMemTable) -> HOME @frmTt1.memX: 4 data, 1 calc, 1 lookup, 1 internal-calc, 1 aggregate')
        and not Has(R, 'memX (TFDMemTable) -> UNRESOLVED'), R.Out);
      FRec.Add('T1b', Kinds = '1,2,3,4,5', Kinds);
      FRec.Add('T1c', TTt.Line(R.Out, 'insert DL_DATASET_HOMES @frmTt1.memX:') =
        'insert DL_DATASET_HOMES @frmTt1.memX:  -> FORM_NAME=frmTt1; DATASET_NAME=memX; DATASET_CLASS=TFDMemTable; DFM_PATH=uTt1.dfm', R.Out);
      var Want: TArray<string>:= ['insert DL_FIELDS_INFO ITEMS|ID:  -> FIELD_KIND=1; FIELD_AS_TYPE=AsInteger; VAR_TYPE=integer',
        'insert DL_FIELDS_INFO ITEMS|UNITID:  -> FIELD_KIND=1; FIELD_AS_TYPE=AsInteger; VAR_TYPE=integer',
        'insert DL_FIELDS_INFO ITEMS|QTY:  -> FIELD_KIND=1; DISPLAY_LABEL=Quantity; FIELD_AS_TYPE=AsInteger; VAR_TYPE=integer',
        'insert DL_FIELDS_INFO ITEMS|PRICE:  -> FIELD_KIND=1; DISPLAY_FORMAT=0.00; FIELD_AS_TYPE=AsFloat; VAR_TYPE=double'];
      var Got: string:= '';
      for var M: TMatch in TRegEx.Matches(R.Out, '^\[\d+\] (insert DL_FIELDS_INFO ITEMS\|[^\n]*)$', [roMultiLine]) do
        Got:= Got + (if Got = '' then '' else #10) + M.Groups[1].Value;
      FRec.Add('T2a', Got = string.Join(#10, Want), Got);
      FRec.Add('T2b', Has(R, 'dataset uTt1.dfm memCopy (TFDMemTable) -> ITEMS (via CopyDataSet qryItems)'), R.Out);
      FRec.Add('T3', C4Rx(R.Out, '(?m)^\[\d+\] insert DL_DATASET_HOMES ' + TRegEx.Escape(LONG_HOME) +
        ':[^\n]*\n  BLOCKED: the home name has 75 characters, more than 68')
        and C4Rx(R.Out, '(?m)^\[\d+\] insert DL_FIELDS_INFO ' + TRegEx.Escape(LONG_HOME) + '\|CODE:[^\n]*\n  BLOCKED: ')
        and (TTt.Count(R.Out, '@frmTt1AVeryLong') = TTt.Count(R.Out, LONG_HOME)), R.Out);
      var L11: string:= TTt.Line(R.Out, 'insert DL_FIELDS_INFO @frmTt1.memY|UNITNAME:');
      FRec.Add('T11', C4Rx(L11, 'FIELD_KIND=3') and not C4Rx(L11, 'LOOKUP_DATASET')
        and Has(R, 'warning: uTt1.dfm memYUNITNAME: lookup field without LookupDataSet'), '[' + L11 + ']' + #10 + R.Out);
      var HZ: string:= TTt.Line(R.Out, 'insert DL_DATASET_HOMES @frmTt1.memZ:');
      var HY: string:= TTt.Line(R.Out, 'insert DL_DATASET_HOMES @frmTt1.memY:');
      FRec.Add('T12a', C4Rx(HZ, 'LINKED_FROM=memX') and Has(R, 'memZ (TFDMemTable) -> HOME @frmTt1.memZ (linked from memX)')
        and (TTt.Line(R.Out, 'insert DL_FIELDS_INFO @frmTt1.memZ|QTY:') <> ''), '[' + HZ + ']' + #10 + R.Out);
      FRec.Add('T12b', C4Rx(HY, 'FIELD_DEFS=FieldDefs = <\\r\\n  item\\r\\n    Name = ''UNITID'''), '[' + HY + ']');
      var B1: string:= TTt.Line(R.Out, 'insert DL_FIELDS_INFO UNITS|NAME:');
      FRec.Add('B1', B1.EndsWith('STRING_SIZE=30; FIELD_PROPS=Required = True\r\nReadOnly = True') and not C4Rx(B1, 'Origin'), '[' + B1 + ']');
      var B2: string:= TTt.Line(R.Out, 'insert DL_FIELDS_INFO @frmTt1.memX|NAME:');
      FRec.Add('B2', B2 = 'insert DL_FIELDS_INFO @frmTt1.memX|NAME:  -> FIELD_KIND=1; DISPLAY_LABEL=Tool name; FIELD_AS_TYPE=AsString; ' +
        'VAR_TYPE=string; STRING_SIZE=40; FIELD_PROPS=Required = True\r\nEditMask = ''>aaa;1;_''', '[' + B2 + ']');
      var B3: string:= TTt.Line(R.Out, 'insert DL_FIELDS_INFO @frmTt1.memX|PRICE:');
      FRec.Add('B3', B3.EndsWith('FIELD_PROPS=Precision = 10\r\nSize = 2'), '[' + B3 + ']');

      // ---- apply, check, round trip ----
      var A: TTtRes:= ReadDfm(X, Dfm + ';' + LongDfm, ['--apply']);
      var R2: TTtRes:= ReadDfm(X, Dfm + ';' + LongDfm, []);
      FRec.Add('T1d', (A.Code = 0) and Has(R2, 'direction dfm-to-repo, 2 changes, 2 blocked'), A.Out + #10 + '---' + #10 + R2.Out);
      var C: TTtRes:= TTt.Eng(Fx, ['repo', 'check', '--repo', X]);
      FRec.Add('T13a', C.Out.Contains(KNOWN_FINDING) and C4Rx(C.Out, 'check: 1 findings') and not C4Rx(C.Out.Replace(KNOWN_FINDING, ''), '@frmTt1'),
        'exit=' + C.Code.ToString + #10 + C.Out);

      // ---- schema 8 ----
      var S8: string:= TPath.Combine(F1, 's8.dlrepo');
      var Rs: TTtRes:= TTt.Schema8(Fx, NewRepo(F1, 'e9'), S8);
      var I8: TTtRes:= TTt.Eng(Fx, ['repo', 'info', '--repo', S8]);
      var R8: TTtRes:= ReadDfm(S8, Dfm, []);
      FRec.Add('T5a', (Rs.Code = 0) and C4Rx(I8.Out, 'schema_version: 8'), Rs.Out + #10 + I8.Out);
      FRec.Add('T5b', (R8.Code = 0) and (TTt.Count(R8.Out, 'run repo migrate --apply') = 1)
        and Has(R8, 'warning: the repository is schema 8: the fields of 3 datasets with no table are not read (run repo migrate --apply)')
        and not Has(R8, '@frmTt1') and Has(R8, 'memX (TFDMemTable) -> UNRESOLVED (no TableName and no SQL in the DFM)'), R8.Out);
      ReadDfm(S8, Dfm, ['--apply']);
      var Before: string:= Backup(S8);
      var M0: TTtRes:= TTt.Eng(Fx, ['repo', 'migrate', '--repo', S8]);
      var M1: TTtRes:= TTt.Eng(Fx, ['repo', 'migrate', '--repo', S8, '--apply']);
      var After: string:= Backup(S8);
      var Same: string:= TRegEx.Replace(TRegEx.Replace(Before, '^#DLREPO 8', '#DLREPO 15', [roMultiLine]), '^META_VALUE=8(\r?)$', 'META_VALUE=15$1',
        [roMultiLine]) + '#end DL_DATASET_HOMES 0'#13#10 + '#end DL_FIELD_PROVENANCE 0'#13#10 + '#end DL_GRID_VIEW_EVENTS 0'#13#10 + '#end DL_DATASET_ORIGINS 0'#13#10 + '#end DL_EVENT_SIDES 0'#13#10'#end DL_DATASET_EVENTS 0'#13#10;
      FRec.Add('T4a', (M0.Code = 0) and C4Rx(M0.Out, 'v8 -> v15: add DL_FIELDS_INFO.LONG_LABEL, SENSITIVE, widen DL_FIELDS_INFO.DESTTABLE 35 to 68, create DL_DATASET_HOMES, DL_FIELD_PROVENANCE, DL_GRID_VIEW_EVENTS, DL_DATASET_ORIGINS, DL_EVENT_SIDES, DL_DATASET_EVENTS, ALIGNMENT -2 to NULL in 0 rows, user_version 15'), M0.Out);
      FRec.Add('T4b', (M1.Code = 0) and C4Rx(TTt.Eng(Fx, ['repo', 'info', '--repo', S8]).Out, 'schema_version: 15') and (After = Same),
        M1.Out + #10 + '---' + #10 + After);
      var Rt: string:= TPath.Combine(F1, 'rt.dlrepo');
      var Bkf: string:= Fx.P('rt.txt');
      TFile.WriteAllText(Bkf, Backup(X), TEncoding.ASCII);
      TTt.Eng(Fx, ['repo', 'restore', '--repo', Rt, '--in', Bkf]);
      var BkText: string:= TTt.Txt(Bkf);
      FRec.Add('T4c', BkText.StartsWith('#DLREPO 15') and BkText.Contains('[DL_DATASET_HOMES @frmTt1.memX]') and (Backup(Rt) = BkText), BkText);

      // ---- write-dfm ----
      var D6: string:= TPath.Combine(Forms('w6'), 'uTt1.dfm');
      TFile.WriteAllText(D6, TRegEx.Replace(TTt.Txt(D6), '^    object memXTOTAL: TFloatField\r\n.*?^    end\r\n', '', [roMultiLine, roSingleLine]), TEncoding.ASCII);
      var Gone: Boolean:= not TTt.Txt(D6).Contains('memXTOTAL');
      var Wd: TTtRes:= TTt.Eng(Fx, ['repo', 'write-dfm', '--repo', X, '--dfm', D6, '--direction', 'repo-to-dfm', '--dataset', 'memX', '--names', 'all',
        '--apply']);
      var T6: string:= TTt.Txt(D6);
      var Bt: string:= TRegEx.Match(TTt.BlockOf(T6, 'memX'), '^    object memXTOTAL\d*: TFloatField\r?\n.*?^    end', [roMultiLine, roSingleLine]).Value;
      FRec.Add('T6a', Gone and (Wd.Code = 0) and Bt.Contains('FieldKind = fkCalculated') and Bt.Contains('DisplayFormat = ''0.0''')
        and (TTt.Count(T6, 'FieldName = ''TOTAL''') = 1), 'gone=' + Gone.ToString + ' exit=' + Wd.Code.ToString + #10 + Wd.Out + #10 + '---' + #10 + T6);
      var Chk: string;
      if Compiles then
      begin
        Chk:= TTt.BuildChecker(Fx);
        var Lf: string:= TTt.DfmFails(Chk, [D6]);
        FRec.Add('T6b', (Chk <> '') and (Lf = ''), Lf);
      end
      else
        FRec.Add('T6b', True, 'SKIP: no rsvars');

      // ---- gen-calc ----
      var W7: string:= Forms('w7');
      var P7: string:= TPath.Combine(W7, 'uTt1.pas');
      TFile.WriteAllText(P7, TRegEx.Replace(TTt.Txt(P7), '^  memX(DOUBLED|TOTAL)\.As\w+ := [^\r\n]*\r\n', '', [roMultiLine]), TEncoding.ASCII);
      var G: TTtRes:= TTt.Eng(Fx, ['repo', 'gen-calc', '--repo', X, '--dfm', TPath.Combine(W7, 'uTt1.dfm'), '--dataset', 'memX', '--apply']);
      var T7: string:= TTt.Txt(P7);
      var Region: string:= '{$REGION ''DLFR memX.OnCalcFields';
      var Rg: Integer:= Max(0, T7.IndexOf(Region));
      var ID: Integer:= T7.IndexOf('memXDOUBLED.AsInteger :=', Rg);
      var IT: Integer:= T7.IndexOf('memXTOTAL.AsFloat :=', Rg);
      FRec.Add('T7a', (G.Code = 0) and T7.Contains(Region) and (ID > 0) and (IT > ID),
        'exit=' + G.Code.ToString + ' D=' + ID.ToString + ' T=' + IT.ToString + #10 + G.Out + #10 + '---' + #10 + T7);
      if Compiles then
      begin
        TFile.WriteAllText(TPath.Combine(W7, 'Tt1Probe.dpr'), 'program Tt1Probe;'#13#10#13#10'uses'#13#10'  uTt1 in ''uTt1.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10,
          TEncoding.ASCII);
        TDirectory.CreateDirectory(TPath.Combine(W7, 'o'));
        var Cb: string:= TT4e10.GatedBat(W7, 'c.bat', ['cd /D "' + W7 + '"',
          'dcc64 -B -Q -NUo -Eo -NSSystem;Winapi;System.Win;Vcl;Data;FireDAC Tt1Probe.dpr']).StdOut;
        FRec.Add('T7b', C4Rx(Cb, 'BUILD_EXITCODE=0') and not C4Rx(Cb, 'Error: [EF]\d+'), TT4e10.Tail(Cb, 5));  // dl:ok magic-literal@1375 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      end
      else
        FRec.Add('T7b', True, 'SKIP: no rsvars');

      // ---- Firebird-side generators skip homes ----
      var O8: string:= Fx.P('orm');
      TDirectory.CreateDirectory(O8);
      var Go: TTtRes:= TTt.Eng(Fx, ['repo', 'gen-orm', '--repo', X, '--code-dir', O8]);
      var Gd: TTtRes:= TTt.Eng(Fx, ['repo', 'gen-dataservice', '--repo', X, '--server-dir', O8, '--client-dir', O8]);
      var Gc: TTtRes:= TTt.Eng(Fx, ['repo', 'gen-const', '--repo', X, '--output', TPath.Combine(O8, 'uConst.pas'), '--dry-run']);
      var Gcu: string:= TPath.Combine(O8, 'uConst2.pas');
      var Gw: TTtRes:= TTt.Eng(Fx, ['repo', 'gen-const', '--repo', X, '--output', Gcu]);
      var Gct: string:= (if TFile.Exists(Gcu) then TTt.Txt(Gcu) else '');
      FRec.Add('T8a', (Go.Code = 0) and C4Rx(Go.Out, 'ITEMS') and not C4Rx(Go.Out, '@frmTt1'), Go.Out);
      FRec.Add('T8b', (Gd.Code = 0) and C4Rx(Gd.Out, 'ITEMS') and not C4Rx(Gd.Out, '@frmTt1'), Gd.Out);
      FRec.Add('T8c', (Gw.Code = 0) and Gct.Contains('''ITEMS''') and not Gct.Contains('@frmTt1'), Gw.Out + #10 + Gc.Out);
      var At: TTtRes:= TTt.Eng(Fx, ['repo', 'alter-table', '--table', '@frmTt1.memX', '--direction', 'repo-to-db', '--connection', 'Database=none.fdb',
        '--repo', X]);
      FRec.Add('T8d', (At.Code <> 0) and C4Rx(At.Out, 'dataset home'), 'exit=' + At.Code.ToString + ' ' + At.Out);

      // ---- --project-dfms ----
      var F9: string:= Forms('f9');
      var Db9: string:= Fx.P('f9.sqlite');
      var Ix: TTtRes:= TTt.Eng(Fx, ['index', F9, '--db', Db9]);
      var Y: string:= NewRepo(Fx.Work, 'y');
      var E9: TTtRes:= ReadDfm(Y, TPath.Combine(F9, 'uTt1.dfm') + ';' + TPath.Combine(F9, 'uTt1Long.dfm'), ['--db', Db9]);
      var P9: TTtRes:= TTt.Eng(Fx, ['repo', 'read-dfm', '--repo', Y, '--project-dfms', '--direction', 'dfm-to-repo', '--db', Db9]);
      var Tl9: string:= TRegEx.Match(P9.Out, '^total [^\n]*$', [roMultiLine]).Value;
      var TlE: string:= TRegEx.Match(E9.Out, '^total [^\n]*$', [roMultiLine]).Value;
      FRec.Add('T9a', (Ix.Code = 0) and (P9.Code = 0) and (Tl9 <> '') and SameText(Tl9, TlE) and C4Rx(Tl9, '^total 7 datasets'),
        'explicit: ' + TlE + #10 + 'project: ' + Tl9 + #10 + P9.Out);
      var U9: TTtRes:= TTt.Eng(Fx, ['repo', 'read-dfm', '--repo', Y, '--project-dfms', '--direction', 'dfm-to-repo']);
      FRec.Add('T9b', U9.Code = 2, 'exit=' + U9.Code.ToString + ' ' + U9.Out);

      // ---- repo check: a home whose DFM is gone ----
      var Cz: string:= TPath.Combine(F1, 'cz.dlrepo');
      var Bz: string:= Fx.P('cz.txt');
      TFile.WriteAllText(Bz, Backup(X), TEncoding.ASCII);
      TTt.Eng(Fx, ['repo', 'restore', '--repo', Cz, '--in', Bz]);
      TFile.Delete(Dfm);
      var C2: TTtRes:= TTt.Eng(Fx, ['repo', 'check', '--repo', Cz]);
      FRec.Add('T13b', C4Rx(C2.Out, 'dataset-home-missing[^\n]*@frmTt1\.memX[^\n]*uTt1\.dfm') and (Backup(Cz) = TTt.Txt(Bz)),
        'exit=' + C2.Code.ToString + #10 + C2.Out);
    except
      on Ex: Exception do
        Sw:= Ex.ClassName + ': ' + Ex.Message;
    end;
  finally
    Fx.Free;
  end;
  if Sw <> '' then
    TT4e10.NotReached(FRec, Mine, FRec.Count, Sw);
end;

procedure TDLT4e10V167Tt1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e10V167Tt1Test.TT4e10Tt1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e10Tt1Check', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e10V167Tt1Test);

end.
