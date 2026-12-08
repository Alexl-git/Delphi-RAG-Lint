unit DLT.T4fs2.HoverDocDirectives;

/// <summary>Twin of run_hover_doc_directives.ps1: a method's directives (virtual; overload; stdcall ...) reach BOTH surfaces -- the CLI
/// `hover --format json` "Directives:" fact and the managed doc block `document --apply` writes above the declaration -- a plain method
/// carries neither (negative control), and the two surfaces render the same text (drift check, asserted only once both are present).</summary>
/// <remarks>One test per Check line of the runner (10 ids; the two "reads" checks run only when the fact exists, as the runner).
/// Every engine call is spawned; the fixture lives in a TC4Fx scratch folder (document --apply rewrites only that copy). Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_doc_directives.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2HoverDocDirectivesTest = class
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
    procedure T1HoverDocDirectivesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T4fs2.Common;

const
  FIXTURE = '''
    unit uHov;

    interface

    type
      THovKit = class(TObject)
      public
        procedure MVirtual; virtual;
        procedure MCombo; virtual; overload; stdcall;
        procedure MPlain;
      end;

    implementation

    procedure THovKit.MVirtual;
    begin
    end;

    procedure THovKit.MCombo;
    begin
    end;

    procedure THovKit.MPlain;
    begin
    end;

    end.
    ''';
  ID_SAME = 'MVirtual: hover and doc block render the SAME directives';

/// <summary>The "Directives:" fact of hover --format json for pQName, '' when absent (Get-HoverFacts + Get-DirectivesFact).</summary>
function HoverDirectives(pFx: TC4Fx; const pDb, pQName: string): string;
begin
  Result:= '';
  var J: TJSONObject:= TS2.Obj(TS2.Hover(pFx, pDb, pQName, 'json'));
  try
    if J = nil then
      Exit;
    var Facts: TJSONArray:= J.GetValue<TJSONArray>('facts', nil);
    if Facts = nil then
      Exit;
    for var V: TJSONValue in Facts do
      if TRegEx.IsMatch(V.Value, '^\s*Directives:') then
        Exit(V.Value);
  finally
    J.Free;
  end;
end;

/// <summary>The Directives text of the doc block written above procedure pMethod, '' when that declaration has no block of its own
/// (Get-DocDirectivesLine: walk upward through its own /// lines only).</summary>
function DocDirectives(const pSource, pMethod: string): string;
begin
  Result:= '';
  var Lines: TArray<string>:= pSource.Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], 'procedure\s+' + pMethod + '\b', [roIgnoreCase]) then
    begin
      for var J: Integer:= I - 1 downto 0 do
      begin
        var T: string:= Lines[J].Trim;
        if T = '' then
          Continue;
        if not T.StartsWith('///') then
          Exit('');
        var M: TMatch:= TRegEx.Match(T, 'Directives:\s*(.+?)\s*(?:</para>)?\s*$', [roIgnoreCase]);
        if M.Success then
          Exit(TRegEx.Replace(M.Groups[1].Value, '</para>\s*$', '').Trim);
      end;
      Exit('');
    end;
end;

procedure TDLT4fs2HoverDocDirectivesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2hdd');
  try
    Fx.Put('fixture\uHov.pas', FIXTURE);
    var Db: string:= Fx.P('hov.sqlite');
    var Code: Integer:= TS2.Index(Fx, Fx.P('fixture'), Db);
    FRec.Add('index exits 0', Code = 0, 'exit=' + IntToStr(Code));
    var HV: string:= HoverDirectives(Fx, Db, 'uHov.THovKit.MVirtual');
    var HC: string:= HoverDirectives(Fx, Db, 'uHov.THovKit.MCombo');
    var HP: string:= HoverDirectives(Fx, Db, 'uHov.THovKit.MPlain');
    FRec.Add('hover MVirtual HAS a Directives fact', HV <> '', 'got: ' + HV);
    FRec.Add('hover MCombo   HAS a Directives fact', HC <> '', 'got: ' + HC);
    if HV <> '' then
      FRec.Add('hover MVirtual reads ''Directives: virtual''', HV.Trim = 'Directives: virtual', 'got: ' + HV.Trim);
    if HC <> '' then
      FRec.Add('hover MCombo reads ''Directives: virtual; overload; stdcall''', HC.Trim = 'Directives: virtual; overload; stdcall', 'got: ' + HC.Trim);
    FRec.Add('hover MPlain has NO Directives fact', HP = '', 'got: ' + HP);
    for var Q: string in ['uHov.THovKit.MVirtual', 'uHov.THovKit.MCombo', 'uHov.THovKit.MPlain'] do
      TS2.Go(Fx, ['document', '--qname', Q, '--db', Db, '--apply', '--no-backup']);
    var Src: string:= Fx.Text('fixture\uHov.pas');
    var DV: string:= DocDirectives(Src, 'MVirtual');
    var DC: string:= DocDirectives(Src, 'MCombo');
    var DP: string:= DocDirectives(Src, 'MPlain');
    FRec.Add('doc block for MVirtual HAS a Directives line', DV <> '', 'got: ' + DV);
    FRec.Add('doc block for MCombo   HAS a Directives line', DC <> '', 'got: ' + DC);
    FRec.Add('doc block for MPlain has NO Directives line', DP = '', 'got: ' + DP);
    if (HV <> '') and (DV <> '') then
    begin
      var H: string:= TRegEx.Replace(HV, '^\s*Directives:\s*', '').Trim;
      FRec.Add(ID_SAME, H = DV.Trim, 'hover=''' + H + ''' doc=''' + DV.Trim + '''');
    end
    else
      FRec.Add(ID_SAME, False, 'skipped -- one or both surfaces rendered nothing, so equality would be vacuous');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2HoverDocDirectivesTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2HoverDocDirectivesTest.T1HoverDocDirectivesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1HoverDocDirectivesCheck', [
    'index exits 0', 'hover MVirtual HAS a Directives fact', 'hover MCombo   HAS a Directives fact',
    'hover MVirtual reads ''Directives: virtual''', 'hover MCombo reads ''Directives: virtual; overload; stdcall''',
    'hover MPlain has NO Directives fact', 'doc block for MVirtual HAS a Directives line', 'doc block for MCombo   HAS a Directives line',
    'doc block for MPlain has NO Directives line', ID_SAME]);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2HoverDocDirectivesTest);

end.
