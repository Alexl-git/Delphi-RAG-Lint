unit DLT.T4ds6.UsagesRw;

/// <summary>Twin of run_usages_rw.ps1: `usages --rw` splits the users of a property or member into readers and writers (property on a plain field, accessor methods, multi-line declarations, Inc/Dec and var/out arguments), names the route of each site, and its text counts equal the JSON arrays.</summary>
/// <remarks>All 41 checks (1:1). Fixture units uProps / uUser / uArgs as .txt plus a generated App.dpr, located by `{ Xn }` anchors. Spawned engine, stdout only (the runner discards stderr). Category t4ds6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_usages_rw.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds6')]
  TDLT4ds6UsagesRwTest = class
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
    procedure T1UsagesRwCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.Math,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds6.Common;

type
  /// <summary>The state of one run: scratch folder, DB, recorder and the anchor lines of the fixture.</summary>
  TRwRun = class
  strict private
    FFx: TC4Fx;
    FDb: string;
    FRec: TC4Rec;
    FD1, FD2, FU1, FU2, FG1, FR1, FR2, FR3, FC1, FW1, FW2, FW3, FB1: Integer;
    FA1, FA2, FA3, FA4, FA5, FA6, FA7: Integer;
    function Rw(const pName: string): TJSONValue;
    procedure Props;
    procedure Accessors;
    procedure Misc;
    procedure Args;
  public
    /// <summary>Builds the fixture and records every check.</summary>
    /// <param name="pRec">The recorder.</param>
    /// <param name="pFx">The scratch folder.</param>
    procedure Run(pRec: TC4Rec; pFx: TC4Fx);
  end;

function TRwRun.Rw(const pName: string): TJSONValue;
begin
  Result:= TT46.Usages(FFx, pName, FDb, ['--rw', '--json']);
end;

function Tgt(pDoc: TJSONValue; const pQn: string): TJSONValue;
begin
  Result:= nil;
  for var O: TJSONObject in C4Objs(pDoc, 'targets') do
    if SameText(C4Str(O, 'qname'), pQn) then
      Exit(O);
end;

function Keys(pArr: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if pArr is TJSONArray then
    for var V: TJSONValue in TJSONArray(pArr) do
      Result:= Result + [Format('%s:%d/%s', [ExtractFileName(C4Str(V, 'path').Replace('/', '\')), C4Int(V, 'line'), C4Str(V, 'via')])];
  TArray.Sort<string>(Result, TComparer<string>.Construct(function(const A, B: string): Integer begin Result:= CompareText(A, B); end));
end;

function Lines(pArr: TJSONValue): TArray<Integer>;
begin
  Result:= nil;
  if pArr is TJSONArray then
    for var V: TJSONValue in TJSONArray(pArr) do
      Result:= Result + [C4Int(V, 'line')];
  TArray.Sort<Integer>(Result);
end;

function SameK(const pActual: TArray<string>; const pExpected: array of string): Boolean;
begin
  var E: TArray<string>:= nil;
  for var S: string in pExpected do
    E:= E + [S];
  TArray.Sort<string>(E, TComparer<string>.Construct(function(const A, B: string): Integer begin Result:= CompareText(A, B); end));
  Result:= string.Join(' ', pActual) = string.Join(' ', E);
end;

function SameL(const pActual: TArray<Integer>; const pExpected: array of Integer): Boolean;
begin
  var E: TArray<Integer>:= nil;
  for var N: Integer in pExpected do
    E:= E + [N];
  TArray.Sort<Integer>(E);
  Result:= Length(pActual) = Length(E);
  if Result then
    for var I: Integer:= 0 to Min(High(E), High(pActual)) do
      if pActual[I] <> E[I] then
        Result:= False;
end;

function Acc(pT: TJSONValue; const pR, pRk, pW, pWk: string): Boolean;
begin
  Result:= (C4Str(pT, 'read_accessor') = pR) and (C4Str(pT, 'read_accessor_kind') = pRk) and (C4Str(pT, 'write_accessor') = pW) and (C4Str(pT, 'write_accessor_kind') = pWk);
end;

function ArgOf(pArr: TJSONValue; pIdx: Integer): string;
begin
  Result:= '';
  if (pArr is TJSONArray) and (TJSONArray(pArr).Count > pIdx) then
    Result:= C4Str(TJSONArray(pArr).Items[pIdx], 'arg');
end;

function Show(const pKeys: TArray<string>): string;
begin
  Result:= 'got: ' + string.Join(' ', pKeys);
end;

function ShowL(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var N: Integer in pLines do
    Result:= Result + IntToStr(N) + ' ';
end;

function Has(const pKeys: TArray<string>; const pKey: string): Boolean;
begin
  Result:= False;
  for var S: string in pKeys do
    if SameText(S, pKey) then
      Exit(True);
end;

procedure TRwRun.Props;
begin
  var Prop: string:= Format('uUser.pas:%d/property', [FR1]);
  var Doc: TJSONValue:= Rw('TFoo.Plain');
  var T: TJSONValue:= Tgt(Doc, 'uProps.TFoo.Plain');
  FRec.Add('3a one target, kind property', (T <> nil) and (C4Str(T, 'kind') = 'property') and (TT46.Cnt(Doc.FindValue('targets')) = 1), 'doc');
  FRec.Add('3b accessors named as fields', Acc(T, 'FPlain', 'field', 'FPlain', 'field'), 'accessors');
  FRec.Add('3c readers = property site + private field mention', SameK(Keys(T.FindValue('readers')), [Prop, Format('uProps.pas:%d/field', [FD2])]), Show(Keys(T.FindValue('readers'))));
  FRec.Add('4 writers = property site + private field mention', SameK(Keys(T.FindValue('writers')), [Format('uUser.pas:%d/property', [FW1]), Format('uProps.pas:%d/field', [FD1])]), Show(Keys(T.FindValue('writers'))));
  FRec.Add('5 TBar.Plain site not attributed to TFoo.Plain', not Has(Keys(T.FindValue('writers')), Format('uUser.pas:%d/property', [FB1])), Show(Keys(T.FindValue('writers'))));
  Doc:= Rw('TFoo.FPlain');
  T:= Tgt(Doc, 'uProps.TFoo.FPlain');
  var Back: Boolean:= False;
  var BP: TJSONValue:= (if T = nil then nil else T.FindValue('backs_properties'));
  if BP is TJSONArray then
    for var V: TJSONValue in TJSONArray(BP) do
      if V.Value = 'uProps.TFoo.Plain' then
        Back:= True;
  FRec.Add('6a field names its property', Back, 'backs_properties');
  FRec.Add('6b field readers include the property site', SameK(Keys(T.FindValue('readers')), [Prop, Format('uProps.pas:%d/field', [FD2])]), Show(Keys(T.FindValue('readers'))));
  FRec.Add('6c field writers include the property site', SameK(Keys(T.FindValue('writers')), [Format('uUser.pas:%d/property', [FW1]), Format('uProps.pas:%d/field', [FD1])]), Show(Keys(T.FindValue('writers'))));
end;

procedure TRwRun.Accessors;
begin
  var Doc: TJSONValue:= Rw('TFoo.GetOther');
  var T: TJSONValue:= Tgt(Doc, 'uProps.TFoo.GetOther');
  var Rd: TArray<string>:= [Format('uUser.pas:%d/property', [FR2]), Format('uProps.pas:%d/getter', [FG1])];
  FRec.Add('7a getter: property site + direct call are readers', SameK(Keys(T.FindValue('readers')), Rd), Show(Keys(T.FindValue('readers'))));
  FRec.Add('7b getter has no writers', TT46.Cnt(T.FindValue('writers')) = 0, Show(Keys(T.FindValue('writers'))));
  T:= Tgt(Rw('TFoo.SetOther'), 'uProps.TFoo.SetOther');
  FRec.Add('7c setter: property site is a writer', SameK(Keys(T.FindValue('writers')), [Format('uUser.pas:%d/property', [FW2])]), Show(Keys(T.FindValue('writers'))));
  FRec.Add('7d setter has no readers', TT46.Cnt(T.FindValue('readers')) = 0, Show(Keys(T.FindValue('readers'))));
  T:= Tgt(Rw('TFoo.Other'), 'uProps.TFoo.Other');
  FRec.Add('8a accessor kinds are method', Acc(T, 'GetOther', 'method', 'SetOther', 'method'), 'accessors');
  FRec.Add('8b readers: property site + direct getter call', SameK(Keys(T.FindValue('readers')), Rd), Show(Keys(T.FindValue('readers'))));
  FRec.Add('8c writers: property site', SameK(Keys(T.FindValue('writers')), [Format('uUser.pas:%d/property', [FW2])]), Show(Keys(T.FindValue('writers'))));
  T:= Tgt(Rw('TFoo.Unused'), 'uProps.TFoo.Unused');
  FRec.Add('9a accessor read from the declaration', (C4Str(T, 'read_accessor') = 'FUnused') and (C4Str(T, 'write_accessor') = 'FUnused'), 'accessors');
  FRec.Add('9b field mention is a reader', SameK(Keys(T.FindValue('readers')), [Format('uProps.pas:%d/field', [FU2])]), Show(Keys(T.FindValue('readers'))));
  FRec.Add('9c field mention is a writer', SameK(Keys(T.FindValue('writers')), [Format('uProps.pas:%d/field', [FU1])]), Show(Keys(T.FindValue('writers'))));
  T:= Tgt(Rw('TFoo.Mixed'), 'uProps.TFoo.Mixed');
  FRec.Add('10a multi-line accessors', Acc(T, 'FMixed', 'field', 'SetMixed', 'method'), 'accessors');
  FRec.Add('10b readers', Has(Keys(T.FindValue('readers')), Format('uUser.pas:%d/property', [FR3])), Show(Keys(T.FindValue('readers'))));
  FRec.Add('10c writers', Has(Keys(T.FindValue('writers')), Format('uUser.pas:%d/property', [FW3])), Show(Keys(T.FindValue('writers'))));
end;

procedure TRwRun.Misc;
begin
  var T: TJSONValue:= Tgt(Rw('TFoo.Touch'), 'uProps.TFoo.Touch');
  FRec.Add('11a a plain routine has calls', Has(Keys(T.FindValue('calls')), Format('uUser.pas:%d/direct', [FC1])), Show(Keys(T.FindValue('calls'))));
  FRec.Add('11b ...and no readers or writers', (TT46.Cnt(T.FindValue('readers')) = 0) and (TT46.Cnt(T.FindValue('writers')) = 0), 'readers or writers present');
  var Doc: TJSONValue:= Rw('Plain');
  var Q: TArray<string>:= nil;
  for var O: TJSONObject in C4Objs(Doc, 'targets') do
    Q:= Q + [C4Str(O, 'qname')];
  TArray.Sort<string>(Q, TComparer<string>.Construct(function(const A, B: string): Integer begin Result:= CompareText(A, B); end));
  FRec.Add('12a bare name: one target per declaration', string.Join(' ', Q) = 'uProps.TBar.Plain uProps.TFoo.Plain', string.Join(' ', Q));
  T:= Tgt(Doc, 'uProps.TBar.Plain');
  FRec.Add('12b TBar.Plain owns its own write', Has(Keys(T.FindValue('writers')), Format('uUser.pas:%d/direct', [FB1])), Show(Keys(T.FindValue('writers'))));
  Doc:= Rw('TFoo.Plain');
  T:= Tgt(Doc, 'uProps.TFoo.Plain');
  var Txt: string:= TT3.Go(FFx, ['usages', '--name', 'TFoo.Plain', '--rw', '--db', FDb]).StdOut;
  FRec.Add('13a text counts = JSON', C4Rx(Txt, Format('readers \(%d\)', [TT46.Cnt(T.FindValue('readers'))])) and C4Rx(Txt, Format('writers \(%d\)', [TT46.Cnt(T.FindValue('writers'))])), 'text: ' + Txt);
  FRec.Add('13b text names the site and the route', C4Rx(Txt, Format('uUser\.pas:%d.*property', [FR1])), 'text: ' + Txt);
  var Miss: Integer:= TT3.Go(FFx, ['usages', '--name', 'NoSuchThing', '--rw', '--json', '--db', FDb]).ExitCode;
  FRec.Add('14 no such symbol: exit 1', Miss = 1, 'exit=' + IntToStr(Miss));
end;

procedure TRwRun.Args;
begin
  var T: TJSONValue:= Tgt(Rw('TArgs.FCnt'), 'uArgs.TArgs.FCnt');
  var Wr: TJSONValue:= T.FindValue('writers');
  var IncDec: Integer:= 0;
  if Wr is TJSONArray then
    for var V: TJSONValue in TJSONArray(Wr) do
      if C4Str(V, 'arg') = 'inc-dec' then
        Inc(IncDec);
  FRec.Add('15a POSITIVE CONTROL: Inc/Dec arguments are writers', SameL(Lines(Wr), [FA1, FA2]), 'writers: ' + ShowL(Lines(Wr)));
  FRec.Add('15b ...and their arg label is inc-dec', IncDec = 2, 'no inc-dec label');
  FRec.Add('15c the read in a longer expression stays a reader (A6); Inc sites are not readers', SameL(Lines(T.FindValue('readers')), [FA6]), 'readers: ' + ShowL(Lines(T.FindValue('readers'))));
  T:= Tgt(Rw('TArgs.FVar'), 'uArgs.TArgs.FVar');
  FRec.Add('16 var argument of a resolved call: reader AND writer', SameL(Lines(T.FindValue('readers')), [FA3]) and SameL(Lines(T.FindValue('writers')), [FA3]) and (ArgOf(T.FindValue('writers'), 0) = 'var-arg'), 'r=' + ShowL(Lines(T.FindValue('readers'))) + ' w=' + ShowL(Lines(T.FindValue('writers'))));
  T:= Tgt(Rw('TArgs.FOut'), 'uArgs.TArgs.FOut');
  FRec.Add('17 out argument: writer only', SameL(Lines(T.FindValue('writers')), [FA3]) and (TT46.Cnt(T.FindValue('readers')) = 0) and (ArgOf(T.FindValue('writers'), 0) = 'out-arg'), 'r=' + ShowL(Lines(T.FindValue('readers'))) + ' w=' + ShowL(Lines(T.FindValue('writers'))));
  T:= Tgt(Rw('TArgs.FVal'), 'uArgs.TArgs.FVal');
  FRec.Add('18 const / by-value arguments stay readers; writers are the := (A6) and the out argument (A7, third position)', SameL(Lines(T.FindValue('readers')), [FA3, FA4 - 1, FA7]) and SameL(Lines(T.FindValue('writers')), [FA6, FA7]), 'r=' + ShowL(Lines(T.FindValue('readers'))) + ' w=' + ShowL(Lines(T.FindValue('writers'))));
  T:= Tgt(Rw('TArgs.FMix'), 'uArgs.TArgs.FMix');
  FRec.Add('19 second-line argument of a var parameter: reader and writer', SameL(Lines(T.FindValue('readers')), [FA4]) and SameL(Lines(T.FindValue('writers')), [FA4]), 'r=' + ShowL(Lines(T.FindValue('readers'))) + ' w=' + ShowL(Lines(T.FindValue('writers'))));
  T:= Tgt(Rw('TArgs.FUnr'), 'uArgs.TArgs.FUnr');
  FRec.Add('20 argument of an UNRESOLVED call stays a reader (not guessed)', SameL(Lines(T.FindValue('readers')), [FA5]) and (TT46.Cnt(T.FindValue('writers')) = 0), 'r=' + ShowL(Lines(T.FindValue('readers'))) + ' w=' + ShowL(Lines(T.FindValue('writers'))));
  T:= Tgt(Rw('TArgs.FLong'), 'uArgs.TArgs.FLong');
  FRec.Add('21 var argument inside a longer expression (FLong + 1) stays a reader', SameL(Lines(T.FindValue('readers')), [FA7]) and (TT46.Cnt(T.FindValue('writers')) = 0), 'r=' + ShowL(Lines(T.FindValue('readers'))) + ' w=' + ShowL(Lines(T.FindValue('writers'))));
  var Txt: string:= TT3.Go(FFx, ['usages', '--name', 'TArgs.FVar', '--rw', '--db', FDb]).StdOut;
  FRec.Add('22 text names the argument kind and the note states the coverage', C4Rx(Txt, '\[arg var-arg\]') and C4Rx(Txt, 'RESOLVED call'), 'text: ' + Txt);
end;

procedure TRwRun.Run(pRec: TC4Rec; pFx: TC4Fx);
const
  CMinAccesses = 6;
begin
  FRec:= pRec;
  FFx:= pFx;
  var Pr: string:= TT46.Fix('uProps.pas.txt');
  var Us: string:= TT46.Fix('uUser.pas.txt');
  var Ar: string:= TT46.Fix('uArgs.pas.txt');
  FFx.Put('uProps.pas', Pr);
  FFx.Put('uUser.pas', Us);
  FFx.Put('uArgs.pas', Ar);
  FFx.Put('App.dpr', 'program App;'#13#10'uses uProps in ''uProps.pas'', uUser in ''uUser.pas'', uArgs in ''uArgs.pas'';'#13#10'begin'#13#10'end.'#13#10);
  FD1:= TT3.LineOfText(Pr, '{ D1 }');
  FD2:= TT3.LineOfText(Pr, '{ D2 }');
  FU1:= TT3.LineOfText(Pr, '{ U1 }');
  FU2:= TT3.LineOfText(Pr, '{ U2 }');
  FG1:= TT3.LineOfText(Pr, '{ G1 }');
  FR1:= TT3.LineOfText(Us, '{ R1 }');
  FR2:= TT3.LineOfText(Us, '{ R2 }');
  FR3:= TT3.LineOfText(Us, '{ R3 }');
  FC1:= TT3.LineOfText(Us, '{ C1 }');
  FW1:= TT3.LineOfText(Us, '{ W1 }');
  FW2:= TT3.LineOfText(Us, '{ W2 }');
  FW3:= TT3.LineOfText(Us, '{ W3 }');
  FB1:= TT3.LineOfText(Us, '{ B1 }');
  FA1:= TT3.LineOfText(Ar, '{ A1 }');
  FA2:= TT3.LineOfText(Ar, '{ A2 }');
  FA3:= TT3.LineOfText(Ar, '{ A3 }');
  FA4:= TT3.LineOfText(Ar, '{ A4 }');
  FA5:= TT3.LineOfText(Ar, '{ A5 }');
  FA6:= TT3.LineOfText(Ar, '{ A6 }');
  FA7:= TT3.LineOfText(Ar, '{ A7 }');
  FDb:= FFx.P('fx.sqlite');
  var Ix: TDLProcResult:= TT3.Go(FFx, ['index', '--project', FFx.P('App.dpr'), '--db', FDb]);
  if Ix.ExitCode <> 0 then
    raise ET46Fixture.Create('fixture did not index: ' + Ix.Both);
  var Health: TTwinRows:= TT3.Sql(FFx, FDb, 'select count(*) n from member_accesses');
  FRec.Add('1 fixture has the property access rows', StrToIntDef(Health.Cell(0, 'n'), 0) >= CMinAccesses, 'member_accesses rows');
  var Plain: TJSONValue:= TT46.Usages(FFx, 'FPlain', FDb, ['--json']);
  FRec.Add('2a plain usages keeps its document', (Plain <> nil) and ((Plain.FindValue('targets') = nil) or (Plain.FindValue('targets') is TJSONNull)) and (Plain.FindValue('reads') <> nil), 'plain document changed');
  FRec.Add('2b plain FPlain lacks the property site R1 (what --rw adds)', not TT46.RowAt(Plain.FindValue('reads'), 'uUser.pas', FR1), 'plain reads');
  Props;
  Accessors;
  Misc;
  Args;
end;

procedure TDLT4ds6UsagesRwTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds6usagesrw');
  var Run: TRwRun:= TRwRun.Create;
  try
    Run.Run(FRec, Fx);
  finally
    Run.Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds6UsagesRwTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds6UsagesRwTest.T1UsagesRwCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsagesRwCheck', ['1 fixture has the property access rows',
    '2a plain usages keeps its document',
    '2b plain FPlain lacks the property site R1 (what --rw adds)',
    '3a one target, kind property',
    '3b accessors named as fields',
    '3c readers = property site + private field mention',
    '4 writers = property site + private field mention',
    '5 TBar.Plain site not attributed to TFoo.Plain',
    '6a field names its property',
    '6b field readers include the property site',
    '6c field writers include the property site',
    '7a getter: property site + direct call are readers',
    '7b getter has no writers',
    '7c setter: property site is a writer',
    '7d setter has no readers',
    '8a accessor kinds are method',
    '8b readers: property site + direct getter call',
    '8c writers: property site',
    '9a accessor read from the declaration',
    '9b field mention is a reader',
    '9c field mention is a writer',
    '10a multi-line accessors',
    '10b readers',
    '10c writers',
    '11a a plain routine has calls',
    '11b ...and no readers or writers',
    '12a bare name: one target per declaration',
    '12b TBar.Plain owns its own write',
    '13a text counts = JSON',
    '13b text names the site and the route',
    '14 no such symbol: exit 1',
    '15a POSITIVE CONTROL: Inc/Dec arguments are writers',
    '15b ...and their arg label is inc-dec',
    '15c the read in a longer expression stays a reader (A6); Inc sites are not readers',
    '16 var argument of a resolved call: reader AND writer',
    '17 out argument: writer only',
    '18 const / by-value arguments stay readers; writers are the := (A6) and the out argument (A7, third position)',
    '19 second-line argument of a var parameter: reader and writer',
    '20 argument of an UNRESOLVED call stays a reader (not guessed)',
    '21 var argument inside a longer expression (FLong + 1) stays a reader',
    '22 text names the argument kind and the note states the coverage']);
  TDUnitX.RegisterTestFixture(TDLT4ds6UsagesRwTest);

end.
