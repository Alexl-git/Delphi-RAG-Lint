unit DLT.T170n.ProfileCallsIdentity;

/// <summary>Twin of run_profile_calls_identity.ps1 (152 PF2): the calls-stage profile (DRAGLINT_PROFILE_CALLS=1) prints one profile line per section of
/// CALL_PROF_NAMES and changes NOTHING the resolver writes. S1-* the table checker can fail (full / empty / 0 entries / unknown / missing section); T1 the
/// profiled `index --resolve-only` log holds every known section exactly once with entries; T2 the unprofiled arm prints no profile line; I1 the five
/// resolver tables dumped from the two arms are line-identical (I1-control: a dump missing its first call_edges row differs, so the comparison can fail).</summary>
/// <remarks>All 9 checks of the runner, one test case each (the ids are the runner's messages). The runner's parse-only mode (-ProfileLog) is not part of the
/// battery run and is not ported. The engine is spawned with DRAGLINT_PROFILE_CALLS set only for the profiled arm (the process variable is cleared again).
/// Scratch folders only. Category t170n.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_profile_calls_identity.ps1 twin.</summary>
  [TestFixture]
  [Category('t170n')]
  TDLT170nProfileCallsIdentityTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ProfileCallsIdentityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  CKnown: array[0..23] of string = ('stream main', 'stream enum-values', 'stream parenless', 'stream member-reads', 'stream value-reads', 'stream type-uses',
    'stream exception-types', 'stream enum-casts', 'stream type-reads', 'stream writes', 'stream arg-uses', 'stream ref-types', 'stream ref-receivers',
    'TypeReceiverCore', 'TypeOfSelectorChain', 'BindExternally', 'BindExternally.DeclUses', 'ResolveTypeNameToSymbol', 'LookupTypeName', 'LocalInScopeAt',
    'LinesOf', 'FileUsesUnits', 'DecideInlineInitType', 'InlineInitMemberType');
  CVals = 'unit uVals;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'type'#10'  TBox = class'#10'  private'#10'    FItems: TList;'#10 +
    '    function GetItem(AIndex: Integer): TBox;'#10'  public'#10'    FCount: Integer;'#10'    FList: TStringList;'#10'    function Child: TBox;'#10 +
    '    property Items[AIndex: Integer]: TBox read GetItem; default;'#10'  end;'#10#10'procedure SetIt(var A: Integer);'#10'procedure GetIt(out A: Integer);'#10 +
    'procedure ByVal(A: Integer);'#10'function MakeBox: TBox;'#10#10'implementation'#10#10'function TBox.GetItem(AIndex: Integer): TBox;'#10'begin'#10 +
    '  Result := TBox(FItems[AIndex]);'#10'end;'#10#10'function TBox.Child: TBox;'#10'begin'#10'  Result := Self;'#10'end;'#10#10 +
    'procedure SetIt(var A: Integer);'#10'begin'#10'  A := A + 1;'#10'end;'#10#10'procedure GetIt(out A: Integer);'#10'begin'#10'  A := 1;'#10'end;'#10#10 +
    'procedure ByVal(A: Integer);'#10'begin'#10'end;'#10#10'function MakeBox: TBox;'#10'begin'#10'  Result := TBox.Create;'#10'end;'#10#10'end.'#10;
  CUser = 'unit uUser;'#10#10'interface'#10#10'procedure Run;'#10'procedure RunInline;'#10#10'implementation'#10#10'uses'#10'  uVals;'#10#10'procedure Run;'#10'var'#10 +
    '  B: TBox;'#10'begin'#10'  B := TBox.Create;'#10'  SetIt(B.FCount);'#10'  GetIt(B.FCount);'#10'  ByVal(B.FCount);'#10'  B.FList.Add(''x'');'#10 +
    '  B.Items[0].Child.FList.Add(''y'');'#10'  B[1].FList.Clear;'#10'  B.Free;'#10'end;'#10#10'procedure RunInline;'#10'begin'#10'  var B := MakeBox;'#10 +
    '  var L := B.FList;'#10'  var C := B.Child;'#10'  L.Add(''z'');'#10'  C.FList.Add(''w'');'#10'  for var S in L do'#10'    ByVal(Length(S));'#10 +
    '  var D := TBox.Create;'#10'  D.FList.Add(v);'#10'  D.Free;'#10'end;'#10#10'end.'#10;
  CApp = 'program ProfApp;'#10#10'uses'#10'  uVals in ''uVals.pas'','#10'  uUser in ''uUser.pas'';'#10#10'begin'#10'  Run;'#10'  RunInline;'#10'end.'#10;

/// <summary>One profile line as the engine prints it (the runner's Fmt-Row).</summary>
function FmtRow(const pName: string; pSec: Double; pN: Int64): string;
begin
  Result:= 'resolve: calls      profile: ' + Format('%-26s %8.2f s %10d entries', [pName, pSec, pN], TFormatSettings.Invariant);
end;

function IsKnown(const pName: string): Boolean;
begin
  Result:= False;
  for var K: string in CKnown do
    if K = pName then
      Exit(True);
end;

/// <summary>The runner's Read-ProfileTable: the profile lines of a log; an unparsed line, an unknown name, a duplicate, a 0-entry row, a missing section or an
/// empty table is an error.</summary>
function ReadTable(const pLines: TArray<string>; out pRows: Integer): TArray<string>;
begin
  Result:= nil;
  var Seen: TList<string>:= TList<string>.Create;
  try
    for var L: string in pLines do
    begin
      if not TRegEx.IsMatch(L, 'resolve: calls\s+profile: ') then
        Continue;
      var M: TMatch:= TRegEx.Match(L, 'profile: (\S+(?: \S+)?)\s+([\d.]+) s\s+(\d+) entries\s*$');
      if not M.Success then
      begin
        Result:= Result + ['unparsed line: ' + L];
        Continue;
      end;
      var Name: string:= M.Groups[1].Value;
      var N: Int64:= StrToInt64(M.Groups[3].Value);
      if not IsKnown(Name) then
        Result:= Result + ['unknown section: ' + Name]
      else if Seen.Contains(Name) then
        Result:= Result + ['duplicate section: ' + Name];
      if N <= 0 then
        Result:= Result + ['0 entries: ' + Name];
      Seen.Add(Name);
    end;
    pRows:= Seen.Count;
    if Seen.Count = 0 then
      Result:= Result + ['empty table']
    else
      for var K: string in CKnown do
        if not Seen.Contains(K) then
          Result:= Result + ['missing section: ' + K];
  finally
    Seen.Free;
  end;
end;

function HasErr(const pErrs: TArray<string>; const pText: string): Boolean;
begin
  Result:= False;
  for var E: string in pErrs do
    if E = pText then
      Exit(True);
end;

function Lines(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>The dump lines of a `sql --output` file without the timing line "N row(s) in M ms".</summary>
function DumpRows(const pPath: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in TFile.ReadAllLines(pPath) do
    if not TRegEx.IsMatch(L, '^\d+ row\(s\) in ') then
      Result:= Result + [L];
end;

procedure TDLT170nProfileCallsIdentityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Full: TArray<string>:= nil;
  for var K: string in CKnown do
    Full:= Full + [FmtRow(K, 0.01, 3)];  // dl:ok magic-literal@18c4 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
  var Rows: Integer:= 0;
  var E: TArray<string>:= ReadTable(Full, Rows);
  FRec.Add('S1-full', (Length(E) = 0) and (Rows = Length(CKnown)), '(rows ' + IntToStr(Rows) + ', errors ' + IntToStr(Length(E)) + ')');
  E:= ReadTable(['stage: calls -- done in 0.1s'], Rows);
  FRec.Add('S1-empty', HasErr(E, 'empty table'), '(' + string.Join('; ', E) + ')');
  E:= ReadTable(Copy(Full, 1, Length(Full)) + [FmtRow('stream main', 0.01, 0)], Rows);
  FRec.Add('S1-zero', HasErr(E, '0 entries: stream main'), '(' + string.Join('; ', E) + ')');
  E:= ReadTable(Full + [FmtRow('NoSuchSection', 0.01, 3)], Rows);
  FRec.Add('S1-unknown', HasErr(E, 'unknown section: NoSuchSection'), '(' + string.Join('; ', E) + ')');
  var NoLinesOf: TArray<string>:= nil;
  for var L: string in Full do
    if not L.Contains('LinesOf') then
      NoLinesOf:= NoLinesOf + [L];
  E:= ReadTable(NoLinesOf, Rows);
  FRec.Add('S1-missing', HasErr(E, 'missing section: LinesOf'), '(' + string.Join('; ', E) + ')');
  var Fx: TC4Fx:= TC4Fx.Create('t170nprofcalls');
  try
    Fx.Put('uVals.pas', CVals);
    Fx.Put('uUser.pas', CUser);
    Fx.Put('ProfApp.dpr', CApp);
    var Proj: string:= Fx.P('ProfApp.dpr');
    var Db: string:= Fx.P('p.sqlite');
    SetEnvironmentVariable('DRAGLINT_PROFILE_CALLS', nil);
    var Ix: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', '--project', Proj, '--db', Db], Fx.Work, 600000);  // dl:ok large-magic-number@ed46, magic-literal@ed46 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    if Ix.ExitCode <> 0 then
      Exit;
    var Logs: array[Boolean] of string;
    var Dbs: array[Boolean] of string;
    for var On: Boolean in [True, False] do
    begin
      var Tag: string:= (if On then 'on' else 'off');
      Dbs[On]:= Fx.P(Tag + '.sqlite');
      TFile.Copy(Db, Dbs[On], True);
      if On then
        SetEnvironmentVariable('DRAGLINT_PROFILE_CALLS', '1')
      else
        SetEnvironmentVariable('DRAGLINT_PROFILE_CALLS', nil);
      try
        var Rr: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', '--project', Proj, '--db', Dbs[On], '--resolve-only'], Fx.Work, 600000);  // dl:ok large-magic-number@c466, magic-literal@c466 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
        Logs[On]:= Rr.Both;
        if Rr.ExitCode <> 0 then
          Exit;
      finally
        SetEnvironmentVariable('DRAGLINT_PROFILE_CALLS', nil);
      end;
    end;
    E:= ReadTable(Lines(Logs[True]), Rows);
    FRec.Add('T1', Length(E) = 0, '(rows ' + IntToStr(Rows) + ' of ' + IntToStr(Length(CKnown)) + '; ' + string.Join('; ', E) + ')');
    var OffProf: Integer:= 0;
    for var L: string in Lines(Logs[False]) do
      if L.Contains('profile:') then
        Inc(OffProf);
    FRec.Add('T2', OffProf = 0, '(profile lines with the switch off: ' + IntToStr(OffProf) + ')');
    var Names: TArray<string>:= ['call_edges', 'member_accesses', 'refs', 'ref_types', 'ref_receivers'];
    var Qs: TArray<string>:= [
      'SELECT ref_id, target_symbol_id, confidence, receiver_type_symbol_id FROM call_edges ORDER BY ref_id',
      'SELECT ref_id, member_symbol_id, mode, accessor_symbol_id, accessor_kind, receiver_type_symbol_id FROM member_accesses ORDER BY ref_id',
      'SELECT id, symbol_id, receiver_text, external_target FROM refs ORDER BY id',
      'SELECT ref_id, type_symbol_id, type_qname, via FROM ref_types ORDER BY ref_id',
      'SELECT ref_id, receiver_ref_id FROM ref_receivers ORDER BY ref_id'];
    var Diff: string:= '';
    var RowsTotal: Integer:= 0;
    for var I: Integer:= 0 to High(Names) do
    begin
      var A: string:= Fx.P('on.' + Names[I] + '.txt');
      var B: string:= Fx.P('off.' + Names[I] + '.txt');
      TDLProcess.Run(TT3.Exe, ['sql', '--db', Dbs[True], '--query', Qs[I], '--limit', '100000000', '--output', A], Fx.Work, 600000);  // dl:ok large-magic-number@407e, magic-literal@407e -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
      TDLProcess.Run(TT3.Exe, ['sql', '--db', Dbs[False], '--query', Qs[I], '--limit', '100000000', '--output', B], Fx.Work, 600000);  // dl:ok large-magic-number@9ef6, magic-literal@9ef6 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
      var Ra: TArray<string>:= DumpRows(A);
      var Rb: TArray<string>:= DumpRows(B);
      Inc(RowsTotal, Length(Ra));
      if string.Join(#10, Ra) <> string.Join(#10, Rb) then
        Diff:= Diff + (if Diff = '' then '' else ',') + Names[I];
    end;
    var Pc: string:= Fx.P('on.call_edges.skip1.txt');
    TDLProcess.Run(TT3.Exe, ['sql', '--db', Dbs[True], '--query',
      'SELECT ref_id, target_symbol_id, confidence, receiver_type_symbol_id FROM call_edges ORDER BY ref_id LIMIT -1 OFFSET 1', '--limit', '100000000', '--output', Pc],
      Fx.Work, 600000);  // dl:ok large-magic-number@e7ae, magic-literal@e7ae -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
    var Rp: TArray<string>:= DumpRows(Pc);
    var Rf: TArray<string>:= DumpRows(Fx.P('on.call_edges.txt'));
    FRec.Add('I1-control', string.Join(#10, Rp) <> string.Join(#10, Rf), '(full ' + IntToStr(Length(Rf)) + ' lines vs skip-1 ' + IntToStr(Length(Rp)) + ' lines)');
    FRec.Add('I1', (Diff = '') and (RowsTotal > 10), '(tables differing: ' + Diff + ' ; dumped lines ' + IntToStr(RowsTotal) + ')');  // dl:ok magic-literal@b3e7 -- REVIEWED 2026-12-18 TESTCONVN: expected value or literal copied from the runner check it twins
  finally
    SetEnvironmentVariable('DRAGLINT_PROFILE_CALLS', nil);
    Fx.Free;
  end;
end;

procedure TDLT170nProfileCallsIdentityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170nProfileCallsIdentityTest.T1ProfileCallsIdentityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProfileCallsIdentityCheck', ['S1-full', 'S1-empty', 'S1-zero', 'S1-unknown', 'S1-missing', 'T1', 'T2', 'I1-control', 'I1']);
  TDUnitX.RegisterTestFixture(TDLT170nProfileCallsIdentityTest);

end.
