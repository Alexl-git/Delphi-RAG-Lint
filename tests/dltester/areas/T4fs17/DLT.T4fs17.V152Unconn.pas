unit DLT.T4fs17.V152Unconn;

/// <summary>Twin of run_v152_UNCONN.ps1 (lane UNCONN, ruling B2, plan D7 / D12, 1.68 G-69): unconnected-control and hanging-handler. Both ids are in `rules --json`, default ON, severity warning; the single-unit fixtures (tests\lint\unconnected-control.pas, hanging-handler.pas) fire on every HIT line and stay silent on every twin line without an index; the cross-unit fixture (tests\lint\unconnected-control.xunit, indexed into a scratch DB) is silent on a control used only from another unit, a handler bound only in a descendant's .dfm and a handler assigned only in another unit while the dead control and the dead handler still fire (a same-named control used by ANOTHER form no longer hides a dead one); positive controls: the same lint WITHOUT the index reports the three index-only cases.</summary>
/// <remarks>Twin of run_v152_UNCONN.ps1; 52 checks as the runner (1:1, same labels, same conditions; the runner's per-name loops are expanded one id per name; the catalog arms print `default ON` and `severity warning` only when exactly one catalog row exists, the twin asserts them with that condition). Fixture line numbers come from the fixture text with the runner's case-insensitive line regexes; lint JSON is read from stdout only (2>$null). The cross-unit fixture is copied into a scratch folder and indexed with TT4fDb.Guard. The runner never starts node; the "node" tag of the slice was a keyword hit. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_UNCONN.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V152UnconnTest = class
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
    procedure T1S17UnconnCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  UcHits: array[0..7] of string = ('btnUcDead', 'chkUcDead', 'edtUcDead', 'bbUcDead', 'mnuUcDead', 'lvUcDead', 'dbeUcDead', 'icbUcDead');
  UcTwins: array[0..13] of string = ('btnUcBound', 'btnUcAction', 'btnUcModal', 'btnUcCode', 'chkUcRead', 'edtUcLinked', 'edtUcFind', 'lblUcText',
    'bbUcClose', 'mnuUcFile', 'mnuUcSep', 'mnuUcOpen', 'lvUcUsed', 'dbeUcWired');
  HhHits: array[0..1] of string = ('hhUnboundClick', 'hhOrphanKeyPress');
  HhTwins: array[0..5] of string = ('btnHhBoundClick', 'hhAssignedClick', 'hhCalledClick', 'edtHhExitExit', 'FormCreate', 'DoHhWork');
  RuleUc = 'unconnected-control';
  RuleHh = 'hanging-handler';
  UcRules = RuleUc + ',command-does-nothing';  { 2.11: buttons and menu items have a rule of their own }
  CatalogIds: array[0..1] of string = (RuleUc, RuleHh);
  UcExact = 8;
  HhExact = 2;

function LineOf(const pPath, pRegex: string): Integer;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], pRegex, [roIgnoreCase]) then
      Exit(I + 1);
  raise EArgumentException.Create('fixture line not found: ' + pRegex + ' in ' + pPath);
end;

function HasLine(const pFinds: TArray<TTwinFind>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in pFinds do
    if F.Line = pLine then
      Exit(True);
end;

function OfRule(const pFinds: TArray<TTwinFind>; const pRule: string): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pFinds do
    if MatchText(F.Rule, pRule.Split([','])) then
      Result:= Result + [F];
end;

/// <summary>The rows of the catalog JSON (`rules --json`): the `rules` array of an object, else the array itself.</summary>
function CatalogRows(const pText: string): TArray<TJSONValue>;
begin
  Result:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  if J = nil then
    Exit;
  try
    var Arr: TJSONValue:= J;
    if J is TJSONObject then
      Arr:= TJSONObject(J).GetValue('rules');
    if Arr is TJSONArray then
      for var V: TJSONValue in TJSONArray(Arr) do
        Result:= Result + [TJSONValue(V.Clone)];
  finally
    J.Free;
  end;
end;

procedure TDLT4fs17V152UnconnTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-unconn');
  var Rows: TArray<TJSONValue>:= nil;
  try
    var Lint: TFunc<string, string, string, TArray<TTwinFind>>:= function(pFile, pRule, pDb: string): TArray<TTwinFind>
      begin
        var A: TArray<string>:= ['lint', pFile, '--rule', pRule, '--json'];
        if pDb <> '' then
          A:= A + ['--db', pDb];
        Result:= OfRule(TTwinKit.FindsOf(TT3.Go(Fx, A).StdOut), pRule);
      end;

    // --- 1. catalog ---
    Rows:= CatalogRows(TT3.Go(Fx, ['rules', '--json']).StdOut);
    for var Id: string in CatalogIds do
    begin
      var Mine: TJSONValue:= nil;
      var Count: Integer:= 0;
      for var R: TJSONValue in Rows do
        if SameText(C4Str(R, 'id'), Id) then
        begin
          Mine:= R;
          Inc(Count);
        end;
      FRec.Add('catalog has ' + Id, Count = 1, 'rows=' + IntToStr(Count));
      if SameText(Id, 'hanging-handler') then FRec.Add(Id + ' default ON', (Count = 1) and (Mine.FindValue('default_enabled') is TJSONTrue))
      else FRec.Add(Id + ' default OFF since 2.9', (Count = 1) and (Mine.FindValue('default_enabled') is TJSONFalse));
      FRec.Add(Id + ' severity warning', (Count = 1) and SameText(C4Str(Mine, 'default_severity'), 'warning'));
    end;

    // --- 2. single-unit fixtures (text evidence) ---
    var Uc: string:= TDLPaths.Repo('tests\lint\unconnected-control.pas');
    var F: TArray<TTwinFind>:= Lint(Uc, UcRules, ''); // dl:ok duplicate-code -- REVIEWED 2026-12-09 DTEST4F: the runner own uc and hh fixture blocks, transcribed 1:1
    for var N: string in UcHits do
      FRec.Add('uc hit ' + N, HasLine(F, LineOf(Uc, '^\s+' + N + '\s*:')));
    for var N: string in UcTwins do
      FRec.Add('uc twin ' + N + ' silent', not HasLine(F, LineOf(Uc, '^\s+' + N + '\s*:')));
    FRec.Add('uc exactly 8 findings (1.68 G-69: + TListView, TDBEdit, TcxImageComboBox)', Length(F) = UcExact, 'findings=' + IntToStr(Length(F)));
    var Hh: string:= TDLPaths.Repo('tests\lint\hanging-handler.pas'); // dl:ok duplicate-code -- REVIEWED 2026-12-09 DTEST4F: the runner own uc and hh fixture blocks, transcribed 1:1
    F:= Lint(Hh, RuleHh, '');
    for var N: string in HhHits do
      FRec.Add('hh hit ' + N, HasLine(F, LineOf(Hh, '^procedure THhForm\.' + N + '\b')));
    for var N: string in HhTwins do
      FRec.Add('hh twin ' + N + ' silent', not HasLine(F, LineOf(Hh, '^procedure THhForm\.' + N + '\b')));
    FRec.Add('hh exactly 2 findings', Length(F) = HhExact, 'findings=' + IntToStr(Length(F)));

    // --- 3. cross-unit fixture with an index ---
    Fx.CopyFixture('tests\lint\unconnected-control.xunit', '');
    var Db: string:= TT4fDb.Guard(Fx.P('xu.sqlite'));
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add('cross-unit index built', TFile.Exists(Db), Db);
    var Base: string:= Fx.P('XuBase.pas');
    var Child: string:= Fx.P('XuChild.pas');
    var Fu: TArray<TTwinFind>:= Lint(Base, UcRules, Db);
    var Fh: TArray<TTwinFind>:= Lint(Base, RuleHh, Db);
    FRec.Add('xu hit btnXuDead (index)', HasLine(Fu, LineOf(Base, '^\s+btnXuDead\s*:')));
    FRec.Add('xu hit btnXuHomonym (index, 1.68 G-69): XuOther uses ITS OWN btnXuHomonym, which no longer hides this one', HasLine(Fu, LineOf(Base, '^\s+btnXuHomonym\s*:')));
    FRec.Add('xu twin btnXuBound silent (index)', not HasLine(Fu, LineOf(Base, '^\s+btnXuBound\s*:')));
    FRec.Add('xu btnXuRemote silent: referenced from XuUser (index)', not HasLine(Fu, LineOf(Base, '^\s+btnXuRemote\s*:')));
    FRec.Add('xu hit xuDeadHandler (index)', HasLine(Fh, LineOf(Base, '^procedure TXuBase\.xuDeadHandler\b')));
    FRec.Add('xu xuChildBound silent: bound in XuChild.dfm (index)', not HasLine(Fh, LineOf(Base, '^procedure TXuBase\.xuChildBound\b')));
    FRec.Add('xu xuRemoteAssigned silent: assigned in XuUser (index)', not HasLine(Fh, LineOf(Base, '^procedure TXuBase\.xuRemoteAssigned\b')));
    FRec.Add('xu twin btnXuBoundClick silent (index)', not HasLine(Fh, LineOf(Base, '^procedure TXuBase\.btnXuBoundClick\b')));
    var Fo: TArray<TTwinFind>:= Lint(Fx.P('XuOther.pas'), UcRules, Db);
    FRec.Add('xu XuOther btnXuHomonym silent: its own code uses it (index)', Length(Fo) = 0, 'findings=' + IntToStr(Length(Fo)));
    var Fc: TArray<TTwinFind>:= Lint(Child, UcRules, Db);
    FRec.Add('xu child: inherited btnXuDead not reported again, btnXuChild bound', Length(Fc) = 0, 'findings=' + IntToStr(Length(Fc)));

    // --- 4. positive control: the same unit without the index ---
    var Nu: TArray<TTwinFind>:= Lint(Base, UcRules, '');
    var Nh: TArray<TTwinFind>:= Lint(Base, RuleHh, '');
    FRec.Add('control: btnXuRemote fires without the index', HasLine(Nu, LineOf(Base, '^\s+btnXuRemote\s*:')));
    FRec.Add('control: xuChildBound fires without the index', HasLine(Nh, LineOf(Base, '^procedure TXuBase\.xuChildBound\b')));
    FRec.Add('control: xuRemoteAssigned fires without the index', HasLine(Nh, LineOf(Base, '^procedure TXuBase\.xuRemoteAssigned\b')));
  finally
    for var R: TJSONValue in Rows do
      R.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs17V152UnconnTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V152UnconnTest.T1S17UnconnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= ['catalog has unconnected-control', 'unconnected-control default OFF since 2.9', 'unconnected-control severity warning',
    'catalog has hanging-handler', 'hanging-handler default ON', 'hanging-handler severity warning'];
  for var N: string in UcHits do
    Result:= Result + ['uc hit ' + N];
  for var N: string in UcTwins do
    Result:= Result + ['uc twin ' + N + ' silent'];
  Result:= Result + ['uc exactly 8 findings (1.68 G-69: + TListView, TDBEdit, TcxImageComboBox)'];
  for var N: string in HhHits do
    Result:= Result + ['hh hit ' + N];
  for var N: string in HhTwins do
    Result:= Result + ['hh twin ' + N + ' silent'];
  Result:= Result + ['hh exactly 2 findings', 'cross-unit index built', 'xu hit btnXuDead (index)',
    'xu hit btnXuHomonym (index, 1.68 G-69): XuOther uses ITS OWN btnXuHomonym, which no longer hides this one', 'xu twin btnXuBound silent (index)',
    'xu btnXuRemote silent: referenced from XuUser (index)', 'xu hit xuDeadHandler (index)', 'xu xuChildBound silent: bound in XuChild.dfm (index)',
    'xu xuRemoteAssigned silent: assigned in XuUser (index)', 'xu twin btnXuBoundClick silent (index)',
    'xu XuOther btnXuHomonym silent: its own code uses it (index)', 'xu child: inherited btnXuDead not reported again, btnXuChild bound',
    'control: btnXuRemote fires without the index', 'control: xuChildBound fires without the index', 'control: xuRemoteAssigned fires without the index'];
end;

initialization
  TC4Registry.Add('T1S17UnconnCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs17V152UnconnTest);

end.
