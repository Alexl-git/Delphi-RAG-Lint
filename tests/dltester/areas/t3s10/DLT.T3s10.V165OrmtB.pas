unit DLT.T3s10.V165OrmtB;

/// <summary>Twin of run_v165_ORMT_B.ps1 (1.65 ORMT-B, ORM redo T4 + T7): `repo adopt-regions` wraps each generated member of an existing ORM unit that carries no region marker in {$REGION 'DB-RAD A-NAME hash=...'} / {$ENDREGION} -- only when the member is, whitespace aside, what the generator writes -- and every other byte is kept: A1 dry run, A2 --apply (marker lines removed = the old bytes, ASCII, CRLF, hashed, paired), A3 second run, A4 hand-edited member kept, A5 update-orm after adopt-regions, A6 untrusted markers REFUSED, A7 --json plan of adopt-regions and update-orm, A8 LF unit stays LF, A9 byte above 127 REFUSED, A10 member inside a hand region, A11 --include-edited.</summary>
/// <remarks>22 runner checks -> 22 tests, 1:1 (ids = the runner's Check names, in the runner's order). Repository and the four generated units are made by spawned engine calls (DLT.T3s10.Common TT10.AdoptFixture); each case copies the fresh units into its own folder (NewCase, with uMicStreamFields.PAS as the runner does since v166 ORMSF166); unit text is Windows-1252 as in the runner. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common,
  DLT.T3s10.Common;

type
  /// <summary>run_v165_ORMT_B.ps1 twin.</summary>
  [TestFixture]  // dl:ok high-response@9c6a -- REVIEWED 2026-12-06 DTEST3: static helper class shared by the t3s10 twins (same as TT3 in t3s1)
  [Category('t3s10')]
  TDLT3s10V165OrmtBTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FRp: string;
    FFresh: string;
    /// <summary>The runner's Adopt: `repo adopt-regions` over the folder with the given extra arguments.</summary>
    /// <param name="pDir">The case folder.</param>
    /// <param name="pMore">The extra arguments.</param>
    /// <returns>Exit code and output.</returns>
    function Adopt(const pDir: string; const pMore: array of string): TOrmRun;
    /// <summary>The runner's RunJson of one verb over the folder (stdout only).</summary>
    /// <param name="pVerb">The repo verb (adopt-regions or update-orm).</param>
    /// <param name="pDir">The case folder.</param>
    /// <returns>Exit code and the JSON text.</returns>
    function VerbJson(const pVerb, pDir: string): TOrmRun;
    /// <summary>The runner's `update-orm --apply` over the folder.</summary>
    /// <param name="pDir">The case folder.</param>
    /// <returns>Exit code and output.</returns>
    function UpdateOrm(const pDir: string): TOrmRun;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OrmtBCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions;

const
  STAMP = '2026-11-23T00:00:00Z';
  SERVER = 'uORDERS_SERVER.PAS';
  HAND_FIX = '  // hand fix'#13#10;
  RX_INHERITED = '(inherited Create\([^\r\n]*\r\n)';
  RX_IMPLEMENTATION = '(?m)^implementation[ \t]*\r\n';
  REGION_4 = 'implementation'#13#10#13#10'{$REGION ''DB-RAD 4''}'#13#10;
  ID_A0 = 'A0 fixture: gen-orm + gen-dataservice wrote the four units';
  ID_A1 = 'A1 dry run: exit 0, adopt lines listed (server Create among them), summary, nothing written';
  ID_A2 = 'A2 --apply: exit 0, marker lines removed = the old bytes, every unit';
  ID_A2B = 'A2b written units: 7-bit ASCII, CRLF only, every adopted start marker hashed and paired';
  ID_A2D = 'A2d the server class declaration and Create are adopted; a routine holding DB-RAD 8 is adopted whole';
  ID_A2C = 'A2c positive control: the strip helper sees a one-character change';
  ID_A3 = 'A3 a second --apply changes nothing';
  ID_A5 = 'A5 update-orm after adopt-regions: exit 0, no REFUSED, every adopted marker kept';
  ID_A4 = 'A4 a hand-edited Create is kept and listed, the other members are adopted';
  ID_A10 = 'A10 a member inside a hand region is not adopted (listed), the others are';
  ID_A11A = 'A11a positive control: the runner hash of the fresh Create body = its marker hash';
  ID_A11B = 'A11b --include-edited: Create adopted, marker hash = the generated hash, not its own body, listed hand-edited';
  ID_A11C = 'A11c a second --include-edited run changes nothing';
  ID_A11D = 'A11d update-orm keeps the edited adopted region (hand code to it): exit 0, the hand line still there';
  ID_A6A = 'A6a untrusted markers, dry run: REFUSED listed, exit 0, nothing written';
  ID_A6B = 'A6b --apply: exit 1, the refused unit unchanged, the server unit written';
  ID_A7A = 'A7a adopt-regions --json: one document, verb, apply=false, units with adopted / kept, summary, nothing written';
  ID_A7D = 'A7d fresh units: no generated member is listed as kept (members inside numbered regions are silent)';
  ID_A7B = 'A7b update-orm --json (T7 plan): one document with units (kind, regions, uses), skipped and a summary';
  ID_A7C = 'A7c --json with a refused unit: skipped[] names it refused, summary.refused = 1';
  ID_A8 = 'A8 an LF unit: adopted, no CR written, strip gives the old bytes';
  ID_A9 = 'A9 a unit with a byte above 127: REFUSED, unchanged, exit 1';

function TDLT3s10V165OrmtBTest.Adopt(const pDir: string; const pMore: array of string): TOrmRun;
begin
  var A: TArray<string>:= ['repo', 'adopt-regions', '--repo', FRp, '--code-dir', pDir, '--server-dir', pDir, '--client-dir', pDir, '--table', 'ORDERS', '--no-backup'];
  for var S: string in pMore do
    A:= A + [S];
  Result:= TT10.Run(FFx, A);
end;

function TDLT3s10V165OrmtBTest.VerbJson(const pVerb, pDir: string): TOrmRun;
begin
  Result:= TT10.RunOut(FFx, ['repo', pVerb, '--repo', FRp, '--code-dir', pDir, '--server-dir', pDir, '--client-dir', pDir, '--table', 'ORDERS', '--json']);
end;

function TDLT3s10V165OrmtBTest.UpdateOrm(const pDir: string): TOrmRun;
begin
  Result:= TT10.Run(FFx, ['repo', 'update-orm', '--repo', FRp, '--code-dir', pDir, '--server-dir', pDir, '--client-dir', pDir, '--table', 'ORDERS', '--no-backup', '--apply']);
end;

/// <summary>The hashes of the four units of a folder, joined (the runners' hash list compare).</summary>
function Hashes(const pDir: string): string;
begin
  Result:= '';
  for var N: string in TT10.UnitNames do
    Result:= Result + (if Result = '' then '' else ',') + TT10.Hash(TPath.Combine(pDir, N));
end;

procedure TDLT3s10V165OrmtBTest.SetupFixture;  // dl:ok cyclomatic-complexity@ace2, cognitive-complexity@7272 -- REVIEWED 2026-12-06 DTEST3: one runner script transcribed check for check; each check id maps to one Add in run order
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t3s10b');
  var Js: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  try
    var Ok: Boolean;
    var GenOut: string;
    TT10.AdoptFixture(FFx, STAMP, FRp, FFresh, Ok, GenOut);
    FRec.Add(ID_A0, Ok, GenOut);
    var Names: TArray<string>:= TT10.UnitNames;

    // A1 dry run
    var D: string:= TT10.NewCase(FFx, FFresh, 'a1', True);
    var Before: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var N: string in Names do
        Before.Add(N, TT10.ReadText(TPath.Combine(D, N)));
      var H0: string:= Hashes(D);
      var R: TOrmRun:= Adopt(D, []);
      FRec.Add(ID_A1, (R.Code = 0) and (Hashes(D) = H0) and C4Rx(R.Out, '(?m)^changed .*uORDERS_SERVER\.PAS$') and C4Rx(R.Out, '(?m)^  adopt A-CREATE: lines \d+-\d+') and
        C4Rx(R.Out, '(?m)^repo adopt-regions: \d+ new, \d+ changed, \d+ unchanged, \d+ skipped; (\d+) region\(s\) to adopt, \d+ member\(s\) kept; dry run$'), R.Out);

      // A2 apply
      R:= Adopt(D, ['--apply']);
      var After: TDictionary<string, string>:= TDictionary<string, string>.Create;
      try
        for var N: string in Names do
          After.Add(N, TT10.ReadText(TPath.Combine(D, N)));
        var OkStrip: Boolean:= True;
        var OkForm: Boolean:= True;
        var Total: Integer:= 0;
        for var N: string in Names do
        begin
          if TT10.StripAdopt(After[N]) <> Before[N] then
            OkStrip:= False;
          if TT10.NonAscii(After[N]) or TT10.BareLf(After[N]) or not TT10.Paired(After[N]) then
            OkForm:= False;
          Inc(Total, Length(TT10.AdoptIds(After[N])));
        end;
        FRec.Add(ID_A2, (R.Code = 0) and OkStrip and (Total >= 4), R.Out + ' total=' + IntToStr(Total));  // dl:ok magic-literal@9efa -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
        FRec.Add(ID_A2B, OkForm and (Total >= 4));  // dl:ok magic-literal@c31d -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
        var Srv: string:= After[SERVER];
        FRec.Add(ID_A2D, TT10.HasId(TT10.AdoptIds(Srv), 'A-TDATASERVICE_ORDERS_SERVER') and TT10.HasId(TT10.AdoptIds(Srv), 'A-CREATE') and
          TRegEx.IsMatch(Srv, '(?s)\{\$REGION ''DB-RAD A-READROW hash=[0-9a-f]{16}''\}\r\nprocedure TDataService_ORDERS_SERVER\.ReadRow.*?\{\$REGION ''DB-RAD 8 .*?\{\$ENDREGION ''DB-RAD 8''\}\r\nend;\r\n\{\$ENDREGION ''DB-RAD A-READROW''\}'), Srv);
        var Flip: string:= TRegEx.Replace(Srv, 'inherited Create', 'inherited  Create', [roIgnoreCase]);
        FRec.Add(ID_A2C, (Flip <> Srv) and (TT10.StripAdopt(Flip) <> Before[SERVER]));

        // A3 second run
        var H3: string:= Hashes(D);
        R:= Adopt(D, ['--apply']);
        FRec.Add(ID_A3, (R.Code = 0) and C4Rx(R.Out, '0 new, 0 changed, 4 unchanged') and (Hashes(D) = H3), R.Out);

        // A5 update-orm after adopt-regions keeps the adopted regions
        R:= UpdateOrm(D);
        var Kept: Boolean:= True;
        var Seen: Integer:= 0;
        for var N: string in Names do
        begin
          var T: string:= TT10.ReadText(TPath.Combine(D, N));
          for var Id: string in TT10.AdoptIds(After[N]) do
          begin
            Inc(Seen);
            if not T.Contains('''DB-RAD ' + Id + ' hash=') then
              Kept:= False;
          end;
        end;
        FRec.Add(ID_A5, (R.Code = 0) and not C4Rx(R.Out, 'REFUSED') and Kept and (Seen >= 4), R.Out);  // dl:ok magic-literal@456a -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins

        // A4 a hand-edited member is kept
        D:= TT10.NewCase(FFx, FFresh, 'a4', True);
        var F: string:= TPath.Combine(D, SERVER);
        var T0: string:= TT10.ReadText(F);
        var T1: string:= TT10.ReplaceEach(T0, RX_INHERITED, function(pM: TMatch): string begin Result:= pM.Groups[1].Value + HAND_FIX; end);
        TT10.WriteText(F, T1);
        R:= Adopt(D, ['--apply']);
        var T2: string:= TT10.ReadText(F);
        FRec.Add(ID_A4, (T1 <> T0) and (R.Code = 0) and C4Rx(R.Out, '(?m)^  keep TDataService_ORDERS_SERVER\.Create: 1 line\(s\) the generator does not write') and  // dl:ok boolean-expression-complexity@67bd -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed
          not TT10.HasId(TT10.AdoptIds(T2), 'A-CREATE') and TT10.HasId(TT10.AdoptIds(T2), 'A-READROW') and (TT10.StripAdopt(T2) = T1), R.Out);

        // A10 a member inside a hand region
        D:= TT10.NewCase(FFx, FFresh, 'a10', True);
        F:= TPath.Combine(D, SERVER);
        T0:= TT10.ReadText(F);
        T1:= TT10.ReplaceEach(T0, '(?s)(constructor TDataService_ORDERS_SERVER\.Create.*?\r\nend;\r\n)',
          function(pM: TMatch): string begin Result:= '{$REGION ''mine''}'#13#10 + pM.Groups[1].Value + '{$ENDREGION}'#13#10; end);
        TT10.WriteText(F, T1);
        R:= Adopt(D, ['--apply']);
        T2:= TT10.ReadText(F);
        FRec.Add(ID_A10, (T1 <> T0) and (R.Code = 0) and C4Rx(R.Out, '(?m)^  keep TDataService_ORDERS_SERVER\.Create: inside the region ''mine''') and
          not TT10.HasId(TT10.AdoptIds(T2), 'A-CREATE') and TT10.HasId(TT10.AdoptIds(T2), 'A-READROW'), R.Out);

        // A11 --include-edited
        D:= TT10.NewCase(FFx, FFresh, 'a11', True);
        F:= TPath.Combine(D, SERVER);
        T0:= TT10.ReadText(F);
        T1:= TT10.ReplaceEach(T0, RX_INHERITED, function(pM: TMatch): string begin Result:= pM.Groups[1].Value + HAND_FIX; end);
        TT10.WriteText(F, T1);
        R:= Adopt(D, ['--apply', '--include-edited']);
        T2:= TT10.ReadText(F);
        var FreshHash, FreshBody, EditHash, EditBody: string;
        TT10.BodyOf(After[SERVER], 'A-CREATE', FreshHash, FreshBody);
        TT10.BodyOf(T2, 'A-CREATE', EditHash, EditBody);
        FRec.Add(ID_A11A, (FreshHash <> '') and (TT10.OrmHash(FreshBody) = FreshHash), FreshHash + ' vs ' + TT10.OrmHash(FreshBody));
        FRec.Add(ID_A11B, (R.Code = 0) and SameText(EditHash, FreshHash) and (TT10.OrmHash(EditBody) <> EditHash) and
          C4Rx(R.Out, '(?m)^  adopt A-CREATE: .*hand-edited: 1 line\(s\)') and (TT10.StripAdopt(T2) = T1), R.Out);
        var H11: string:= TT10.Hash(F);
        R:= Adopt(D, ['--apply', '--include-edited']);
        FRec.Add(ID_A11C, (R.Code = 0) and (TT10.Hash(F) = H11), R.Out);
        R:= UpdateOrm(D);
        FRec.Add(ID_A11D, (R.Code = 0) and TT10.ReadText(F).Contains('// hand fix') and not C4Rx(R.Out, 'REFUSED'), R.Out);

        // A6 untrusted markers
        D:= TT10.NewCase(FFx, FFresh, 'a6', True);
        var Fu: string:= TPath.Combine(D, 'uORDERS.PAS');
        TT10.WriteText(Fu, TRegEx.Replace(TT10.ReadText(Fu), RX_IMPLEMENTATION, REGION_4, [roIgnoreCase]));
        var Hu: string:= TT10.Hash(Fu);
        var Fs: string:= TPath.Combine(D, SERVER);
        var Hs: string:= TT10.Hash(Fs);
        R:= Adopt(D, []);
        FRec.Add(ID_A6A, (R.Code = 0) and C4Rx(R.Out, '(?m)^skipped .*uORDERS\.PAS: REFUSED, the unit is left unchanged: ') and (TT10.Hash(Fu) = Hu) and (TT10.Hash(Fs) = Hs), R.Out);
        R:= Adopt(D, ['--apply']);
        FRec.Add(ID_A6B, (R.Code = 1) and (TT10.Hash(Fu) = Hu) and (TT10.Hash(Fs) <> Hs), R.Out);

        // A7 --json
        D:= TT10.NewCase(FFx, FFresh, 'a7', True);
        var H7: string:= Hashes(D);
        R:= VerbJson('adopt-regions', D);
        var J: TJSONValue:= TT10.Doc(Js, R.Out);
        var SrvJ: TJSONObject:= TT10.UnitEnding(J, 'uORDERS_SERVER.PAS');
        var Adopted: TJSONValue:= (if SrvJ = nil then nil else SrvJ.FindValue('adopted'));
        var CreateOk: Integer:= 0;
        if Adopted is TJSONArray then
          for var E: TJSONValue in TJSONArray(Adopted) do
            if SameText(C4Str(E, 'id'), 'A-CREATE') and (TT10.Num(E, 'first_line') > 0) and (TT10.Num(E, 'last_line') >= TT10.Num(E, 'first_line')) then
              Inc(CreateOk);
        FRec.Add(ID_A7A, (R.Code = 0) and (J <> nil) and SameText(C4Str(J, 'verb'), 'adopt-regions') and TT10.IsFalse(J, 'apply') and (C4Len(J, 'units') = 4) and  // dl:ok boolean-expression-complexity@6ded, magic-literal@6ded -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed; REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
          (SrvJ <> nil) and SameText(C4Str(SrvJ, 'kind'), 'changed') and (CreateOk = 1) and TT10.HasKey(SrvJ, 'diff') and
          (TT10.Num(J.FindValue('summary'), 'adopted') >= 4) and (TT10.Num(J.FindValue('summary'), 'changed') >= 1) and (Hashes(D) = H7), R.Out);  // dl:ok magic-literal@d4ab -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
        var KeptCount: Integer:= 0;
        for var U: TJSONObject in C4Objs(J, 'units') do
          Inc(KeptCount, C4Len(U, 'kept'));
        var OrmJ: TJSONObject:= TT10.UnitEnding(J, 'uORDERS.PAS');
        FRec.Add(ID_A7D, (J <> nil) and (KeptCount = 0) and (OrmJ <> nil) and (C4Len(OrmJ, 'adopted') >= 3));  // dl:ok magic-literal@c71a -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
        R:= VerbJson('update-orm', D);
        J:= TT10.Doc(Js, R.Out);
        var Units: TArray<TJSONObject>:= C4Objs(J, 'units');
        FRec.Add(ID_A7B, (R.Code = 0) and (J <> nil) and SameText(C4Str(J, 'verb'), 'update-orm') and (Length(Units) = 4) and TT10.HasKey(Units[0], 'kind') and  // dl:ok boolean-expression-complexity@7ced, magic-literal@7ced -- REVIEWED 2026-12-06 DTEST3: the runner single Check condition ported 1:1; splitting it would hide which clause of the runner check failed; REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
          TT10.HasKey(J, 'summary') and TT10.HasKey(J.FindValue('summary'), 'unchanged') and (TT10.Num(J.FindValue('summary'), 'refused') = 0), R.Out);
        // A7c: a refused unit is in the JSON plan as refused
        Fu:= TPath.Combine(D, 'uORDERS.PAS');
        TT10.WriteText(Fu, TRegEx.Replace(TT10.ReadText(Fu), RX_IMPLEMENTATION, REGION_4, [roIgnoreCase]));
        R:= VerbJson('adopt-regions', D);
        J:= TT10.Doc(Js, R.Out);
        var RefusedN: Integer:= 0;
        if J <> nil then
          for var E: TJSONObject in C4Objs(J, 'skipped') do
            if TT10.HasKey(E, 'refused') and (E.FindValue('refused') is not TJSONFalse) and C4Str(E, 'text').ToLower.Contains('uorders.pas') then
              Inc(RefusedN);
        FRec.Add(ID_A7C, (J <> nil) and (TT10.Num(J.FindValue('summary'), 'refused') = 1) and (RefusedN = 1), R.Out);

        // A8 an LF unit stays LF
        D:= TT10.NewCase(FFx, FFresh, 'a8', True);
        F:= TPath.Combine(D, SERVER);
        var Lf: string:= TT10.ReadText(F).Replace(#13#10, #10);
        TT10.WriteText(F, Lf);
        R:= Adopt(D, ['--apply']);
        var T: string:= TT10.ReadText(F);
        FRec.Add(ID_A8, (R.Code = 0) and (Length(TT10.AdoptIds(T)) >= 2) and not T.Contains(#13) and (TT10.StripAdopt(T) = Lf), R.Out);

        // A9 a byte above 127
        D:= TT10.NewCase(FFx, FFresh, 'a9', True);
        F:= TPath.Combine(D, SERVER);
        TT10.WriteText(F, TRegEx.Replace(TT10.ReadText(F), '(?m)^implementation', '// caf' + Char($E9) + #13#10 + 'implementation', [roIgnoreCase]));  // dl:ok magic-literal@d617 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
        var H9: string:= TT10.Hash(F);
        R:= Adopt(D, ['--apply']);
        FRec.Add(ID_A9, (R.Code = 1) and C4Rx(R.Out, 'uORDERS_SERVER\.PAS: REFUSED') and (TT10.Hash(F) = H9), R.Out);
      finally
        After.Free;
      end;
    finally
      Before.Free;
    end;
  finally
    Js.Free;
    FFx.Free;
    FFx:= nil;
  end;
end;

procedure TDLT3s10V165OrmtBTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165OrmtBTest.T1OrmtBCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmtBCheck', [ID_A0, ID_A1, ID_A2, ID_A2B, ID_A2D, ID_A2C, ID_A3, ID_A5, ID_A4, ID_A10, ID_A11A, ID_A11B, ID_A11C, ID_A11D,
    ID_A6A, ID_A6B, ID_A7A, ID_A7D, ID_A7B, ID_A7C, ID_A8, ID_A9]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165OrmtBTest);

end.
