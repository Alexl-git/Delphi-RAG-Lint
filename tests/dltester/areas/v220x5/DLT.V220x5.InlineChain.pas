unit DLT.V220x5.InlineChain;

/// <summary>2.2 lane X5: the resolver types an untyped inline var from a helper chain of more than one step
/// (`var U := S.Trim.ToUpper`, `var K := S.Substring(1).Trim`) and reaches a generic list element through
/// `Items[]` -- bare inside a method of a list class, and on a value whose type is an alias of a library generic
/// (`TPlainList = TList&lt;TOrder&gt;`).</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only) and
/// asked, per probe member name, for its stored external target and call edge. Controls: forms that resolved before
/// this lane (one helper step, `Self[1]`, `L.Items[0]` on a list class) must still resolve, and a chain through a
/// member the string helper does not declare must stay untyped. Category v220x5.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  EX5Setup = class(Exception);

  /// <summary>Inline var typing through helper chains and generic Items[].</summary>
  [TestFixture]
  [Category('v220x5')]
  TDLV220X5InlineChain = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A call on an inline var typed by a helper chain binds the library helper member.</summary>
    /// <param name="pName">The member called on the var.</param>
    /// <param name="pTarget">Its expected external target.</param>
    [Test]
    [TestCase('two helper steps', 'StartsWith,System.SysUtils.TStringHelper.StartsWith')]
    [TestCase('a step with arguments', 'EndsWith,System.SysUtils.TStringHelper.EndsWith')]
    [TestCase('head is a typed inline var', 'IndexOf,System.SysUtils.TStringHelper.IndexOf')]
    [TestCase('Copy of a string', 'CountChar,System.SysUtils.TStringHelper.CountChar')]
    [TestCase('a sum led by a string', 'QuotedString,System.SysUtils.TStringHelper.QuotedString')]
    [TestCase('control: one helper step', 'Contains,System.SysUtils.TStringHelper.Contains')]
    procedure HelperChainVarIsTyped(const pName, pTarget: string);
    /// <summary>A member of a generic list element binds the project method.</summary>
    /// <param name="pName">The element member called.</param>
    /// <param name="pTarget">Its expected project target.</param>
    [Test]
    [TestCase('bare Items[I] in a list method', 'Amount,X5Cases.TOrder.Amount')]
    [TestCase('Items[0] on an alias of TList', 'Pack,X5Cases.TOrder.Pack')]
    [TestCase('inline var from alias Items[0]', 'Seal,X5Cases.TOrder.Seal')]
    [TestCase('control: Self[1]', 'Price,X5Cases.TOrder.Price')]
    [TestCase('control: L.Items[0] on a list class', 'Ship,X5Cases.TOrder.Ship')]
    procedure ListElementMemberBinds(const pName, pTarget: string);
    /// <summary>Negative control: a chain through a member the helper does not declare leaves the var untyped.</summary>
    [Test] procedure UnknownHelperStepStaysUntyped;
    /// <summary>Negative control: a sum led by an Integer is no string.</summary>
    [Test] procedure SumLedByIntegerIsNoString;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'X5Fx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v220 X5: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  NO_TARGET = '|';
  DPR =
    'program X5Fx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  X5Cases in ''X5Cases.pas'';'#10 +
    'begin'#10'  RunAll(''x'');'#10'end.'#10;
  CASES =
    'unit X5Cases;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes, System.Generics.Collections;'#10 +
    'type'#10 +
    '  TOrder = class'#10'  public'#10 +
    '    function Amount: Double;'#10'    function Price: Double;'#10 +
    '    procedure Ship;'#10'    procedure Pack;'#10'    procedure Seal;'#10'  end;'#10 +
    '  TOrderList = class(TObjectList<TOrder>)'#10'  public'#10 +
    '    function Total: Double;'#10'    function Second: Double;'#10'  end;'#10 +
    '  TPlainList = TList<TOrder>;'#10 +
    'procedure RunAll(const pText: string);'#10 +
    'implementation'#10 +
    'function TOrder.Amount: Double;'#10'begin'#10'  Result := 1;'#10'end;'#10 +
    'function TOrder.Price: Double;'#10'begin'#10'  Result := 2;'#10'end;'#10 +
    'procedure TOrder.Ship;'#10'begin'#10'end;'#10 +
    'procedure TOrder.Pack;'#10'begin'#10'end;'#10 +
    'procedure TOrder.Seal;'#10'begin'#10'end;'#10 +
    'function TOrderList.Total: Double;'#10'var'#10'  I: Integer;'#10'begin'#10'  Result := 0;'#10 +
    '  for I := 0 to Count - 1 do'#10'    Result := Result + Items[I].Amount;'#10'end;'#10 +
    'function TOrderList.Second: Double;'#10'begin'#10'  Result := Self[1].Price;'#10'end;'#10 +
    'procedure RunAll(const pText: string);'#10'var'#10'  L: TOrderList;'#10'  P: TPlainList;'#10'begin'#10 +
    '  var S := pText.Trim;'#10'  if S.Contains(''a'') then'#10'    Exit;'#10 +
    '  var U := pText.Trim.ToUpper;'#10'  if U.StartsWith(''B'') then'#10'    Exit;'#10 +
    '  var K := pText.Substring(1).Trim;'#10'  if K.EndsWith(''z'') then'#10'    Exit;'#10 +
    '  var V := S.ToLower.Trim;'#10'  if V.IndexOf(''q'') > 0 then'#10'    Exit;'#10 +
    '  var Z := pText.Trim.NoSuchThing;'#10'  Z.Frobnicate;'#10 +
    '  var C2 := Copy(pText, 1, 2);'#10'  if C2.CountChar(''c'') > 0 then'#10'    Exit;'#10 +
    '  var B2 := pText.TrimRight + '' '';'#10'  if B2.QuotedString = '''' then'#10'    Exit;'#10 +
    '  var N2 := Length(pText) + 1;'#10'  if N2.ToHexString = '''' then'#10'    Exit;'#10 +
    '  L := TOrderList.Create;'#10'  L.Items[0].Ship;'#10 +
    '  P := TPlainList.Create;'#10'  P.Items[0].Pack;'#10 +
    '  var E := P.Items[0];'#10'  E.Seal;'#10 +
    'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV220X5InlineChain.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220x5');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'X5Cases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'x5.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', LIBRARY_DB]);
    if not TFile.Exists(FDb) then
      raise EX5Setup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v220 X5: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV220X5InlineChain.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<external target>|<qualified name of the call edge target>' of the call or member access named pName; the
  resolved row wins when the name has several refs (MAX: '|' sorts before any text) }
function TDLV220X5InlineChain.Probe(const pName: string): string;
begin
  var Sql: string:= 'SELECT MAX(COALESCE(r.external_target, '''') || ''|'' || COALESCE(s.qualified_name, '''')) ' +
    'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols s ON s.id = e.target_symbol_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise EX5Setup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV220X5InlineChain.HelperChainVarIsTyped(const pName, pTarget: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(pTarget + NO_TARGET, Probe(pName), pName);
end;

procedure TDLV220X5InlineChain.ListElementMemberBinds(const pName, pTarget: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET + pTarget, Probe(pName), pName);
end;

procedure TDLV220X5InlineChain.UnknownHelperStepStaysUntyped;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET, Probe('Frobnicate'));
end;

procedure TDLV220X5InlineChain.SumLedByIntegerIsNoString;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(Probe('ToHexString').StartsWith('System.SysUtils.TStringHelper'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220X5InlineChain);

end.
