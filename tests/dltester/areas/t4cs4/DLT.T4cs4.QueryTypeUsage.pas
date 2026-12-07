unit DLT.T4cs4.QueryTypeUsage;

/// <summary>Twin of run_query_type_usage.ps1: `query type-usage --in &lt;f&gt; --names A,B,C` reports which of the names the file really REFERENCES (declaration, construction through the member-access receiver_text, inheritance) and NOT a type named only in a comment, only in a string literal or never; stdout is the JSON document alone; text output marks REFERENCED and states the name-keyed limitation; missing --names / --in exit 2; --names-file skips # and blank lines.</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1. The JSON rows are read as a TJSONArray of {name, referenced, kinds}. Spawned engine; stdout only for the JSON checks (the runner's 2&gt;$null). Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_type_usage.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4QueryTypeUsageTest = class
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
    procedure T1TypeUsageCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_PARSES = 'JSON output parses';
  ID_ONLYJSON = 'stdout is the JSON document and nothing else';
  ID_DECL = 'declaration is a reference';
  ID_INH = 'inheritance is a reference';
  ID_CREATE = 'construction is a reference';
  ID_COMMENT = 'a type named only in a COMMENT is not reported';
  ID_LITERAL = 'a type named only in a STRING LITERAL is not reported';
  ID_NEVER = 'a type never mentioned at all is not reported';
  ID_KIND = 'construction contributes a member-access kind';
  ID_TXTREF = 'text output marks the referenced one';
  ID_TXTLIM = 'text output states the name-keyed limitation';
  ID_NONAMES = 'missing --names exits 2';
  ID_NOIN = 'missing --in exits 2';
  ID_NAMESFILE = '--names-file is read (and # / blank lines skipped)';
  NAMES = 'TUsedInDecl,TUsedInCreate,TUsedAsAncestor,TNeverUsed,TOnlyInComment,TOnlyInLiteral';

/// <summary>The row of one name in the JSON array.</summary>
function RowOf(pRows: TJSONValue; const pName: string): TJSONValue;
begin
  Result:= nil;
  if pRows is TJSONArray then
    for var E: TJSONValue in TJSONArray(pRows) do
      if C4Str(E, 'name') = pName then
        Exit(E);
end;

/// <summary>The runner's Ref: the referenced flag of one name; nil row = not true.</summary>
function IsRef(pRows: TJSONValue; const pName: string; pWant: Boolean): Boolean;
begin
  var R: TJSONValue:= RowOf(pRows, pName);
  Result:= (R <> nil) and (C4IsTrue(R, 'referenced') = pWant);
end;

/// <summary>The runner's Kinds: the comma-joined key names of the row's kinds object.</summary>
function KindsOf(pRows: TJSONValue; const pName: string): string;
begin
  Result:= '';
  var R: TJSONValue:= RowOf(pRows, pName);
  var K: TJSONValue:= (if R = nil then nil else TJSONObject(R).GetValue('kinds'));
  if K is TJSONObject then
    for var P: TJSONPair in TJSONObject(K) do
      Result:= Result + (if Result = '' then '' else ',') + P.JsonString.Value;
end;

procedure TDLT4cs4QueryTypeUsageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4typeusage');
  try
    Fx.Put('uTypes.pas', '''
      unit uTypes;
      interface
      type
        TUsedInDecl     = class end;
        TUsedInCreate   = class constructor Create; end;
        TUsedAsAncestor = class end;
        TNeverUsed      = class end;
        TOnlyInComment  = class end;
        TOnlyInLiteral  = class end;
      implementation
      constructor TUsedInCreate.Create;
      begin
      end;
      end.
      ''');
    Fx.Put('uProbe.pas', '''
      unit uProbe;
      interface
      uses uTypes;
      type
        TChild = class(TUsedAsAncestor)
        end;
      procedure Run;
      implementation
      // TOnlyInComment is named here and NOWHERE else -- a comment is not a reference.
      procedure Run;
      var
        D: TUsedInDecl;
        C: TUsedInCreate;
        S: string;
      begin
        D := nil;
        C := TUsedInCreate.Create;
        S := 'TOnlyInLiteral';   // a string literal is not a reference either
        Writeln(S, Integer(D <> nil), Integer(C <> nil));
      end;
      end.
      ''');
    Fx.Put('App.dpr', '''
      program App;
      uses
        uTypes in 'uTypes.pas',
        uProbe in 'uProbe.pas';
      begin
        Run;
      end.
      ''');
    var Db: string:= Fx.P('app.sqlite');
    var Probe: string:= Fx.P('uProbe.pas');
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    var Js: string:= TT3.Go(Fx, ['query', 'type-usage', '--in', Probe, '--names', NAMES, '--db', Db, '--json']).StdOut;
    var Rows: TJSONValue:= TJSONObject.ParseJSONValue(Js);
    try
      FRec.Add(ID_PARSES, Rows <> nil, Js.Split([#10])[0]);
      FRec.Add(ID_ONLYJSON, Js.TrimLeft.StartsWith('['), Js);
      FRec.Add(ID_DECL, IsRef(Rows, 'TUsedInDecl', True), KindsOf(Rows, 'TUsedInDecl'));
      FRec.Add(ID_INH, IsRef(Rows, 'TUsedAsAncestor', True), KindsOf(Rows, 'TUsedAsAncestor'));
      FRec.Add(ID_CREATE, IsRef(Rows, 'TUsedInCreate', True), KindsOf(Rows, 'TUsedInCreate'));
      FRec.Add(ID_COMMENT, IsRef(Rows, 'TOnlyInComment', False), '');
      FRec.Add(ID_LITERAL, IsRef(Rows, 'TOnlyInLiteral', False), '');
      FRec.Add(ID_NEVER, IsRef(Rows, 'TNeverUsed', False), '');
      FRec.Add(ID_KIND, C4Rx(KindsOf(Rows, 'TUsedInCreate'), 'member-access'), KindsOf(Rows, 'TUsedInCreate'));
    finally
      Rows.Free;
    end;
    var Txt: string:= TT3.Go(Fx, ['query', 'type-usage', '--in', Probe, '--names', 'TUsedInDecl,TNeverUsed', '--db', Db]).Both;
    FRec.Add(ID_TXTREF, C4Rx(Txt, 'TUsedInDecl\s+REFERENCED'), Txt);
    FRec.Add(ID_TXTLIM, C4Rx(Txt, 'name-keyed'), Txt);
    var R1: TDLProcResult:= TT3.Go(Fx, ['query', 'type-usage', '--in', Probe, '--db', Db]);
    FRec.Add(ID_NONAMES, R1.ExitCode = 2, 'exit ' + IntToStr(R1.ExitCode));
    var R2: TDLProcResult:= TT3.Go(Fx, ['query', 'type-usage', '--names', 'TUsedInDecl', '--db', Db]);
    FRec.Add(ID_NOIN, R2.ExitCode = 2, 'exit ' + IntToStr(R2.ExitCode));
    Fx.Put('names.txt', '# comment lines and blanks are skipped'#13#10#13#10'TUsedInDecl'#13#10'TNeverUsed'#13#10);
    var Jf: string:= TT3.Go(Fx, ['query', 'type-usage', '--in', Probe, '--names-file', Fx.P('names.txt'), '--db', Db, '--json']).StdOut;
    var Rf: TJSONValue:= TJSONObject.ParseJSONValue(Jf);
    try
      var N: Integer:= (if Rf is TJSONArray then TJSONArray(Rf).Count else -1);
      FRec.Add(ID_NAMESFILE, (Rf <> nil) and (N = 2) and IsRef(Rf, 'TUsedInDecl', True), 'rows: ' + IntToStr(N));
    finally
      Rf.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4QueryTypeUsageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4QueryTypeUsageTest.T1TypeUsageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TypeUsageCheck', [ID_PARSES, ID_ONLYJSON, ID_DECL, ID_INH, ID_CREATE, ID_COMMENT, ID_LITERAL, ID_NEVER, ID_KIND, ID_TXTREF, ID_TXTLIM, ID_NONAMES, ID_NOIN, ID_NAMESFILE]);
  TDUnitX.RegisterTestFixture(TDLT4cs4QueryTypeUsageTest);

end.
