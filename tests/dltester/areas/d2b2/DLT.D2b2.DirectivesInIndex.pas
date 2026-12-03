unit DLT.D2b2.DirectivesInIndex;

/// <summary>symbols.directives carries every routine directive, lowercase, in declaration order (run_directives_in_index.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_directives_in_index.ps1 (48 checks -> 48 tests, data driven with TestCase). Category d2b2.
/// PLAN A T2. POSITIVE: one routine per directive, combinations and `external`; WRAPPED: a directive on the next
/// line is read from the AST; NEGATIVE: a routine without directives has the field present and empty;
/// CONTROL: modifiers unchanged and is_virtual keeps its v12 meaning (presence asserted before value).
/// In-process: index and `query --json` are read-only verbs of the same engine that wrote the DB.</remarks>

interface

uses
  System.JSON,
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>The directives column of the index.</summary>
  [TestFixture]
  [Category('d2b2')]
  TDLD2b2DirectivesInIndexTest = class
  strict private
    FWork: string;
    FIndexExit: Integer;
    FDb: string;
    FOwned: TObjectList<TJSONValue>;
    function Sym(const pName: string): TJSONObject;
  public
    /// <summary>Stages the fixture and indexes it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees parsed JSON and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>POSITIVE / WRAPPED: the directives text of one routine.</summary>
    /// <param name="pName">Routine name.</param>
    /// <param name="pExpected">Expected space-joined directives.</param>
    [Test]
    [TestCase('MVirtual', 'MVirtual,virtual')]
    [TestCase('MDynamic', 'MDynamic,dynamic')]
    [TestCase('MOverride', 'MOverride,override')]
    [TestCase('MAbstract', 'MAbstract,virtual abstract')]
    [TestCase('MOverload', 'MOverload,overload')]
    [TestCase('MReintroduce', 'MReintroduce,reintroduce')]
    [TestCase('MFinal', 'MFinal,virtual final')]
    [TestCase('MStatic', 'MStatic,static')]
    [TestCase('MAssembler', 'MAssembler,assembler')]
    [TestCase('MExport', 'MExport,export')]
    [TestCase('MInline', 'MInline,inline')]
    [TestCase('MDeprecated', 'MDeprecated,deprecated')]
    [TestCase('MPlatform', 'MPlatform,platform')]
    [TestCase('MExperimental', 'MExperimental,experimental')]
    [TestCase('MMessage', 'MMessage,message')]
    [TestCase('MStdcall', 'MStdcall,stdcall')]
    [TestCase('MCdecl', 'MCdecl,cdecl')]
    [TestCase('MPascal', 'MPascal,pascal')]
    [TestCase('MRegister', 'MRegister,register')]
    [TestCase('MSafecall', 'MSafecall,safecall')]
    [TestCase('MWinapi', 'MWinapi,winapi')]
    [TestCase('MVarargs', 'MVarargs,varargs')]
    [TestCase('MCombo', 'MCombo,virtual overload stdcall')]
    [TestCase('FreeExternal', 'FreeExternal,external')]
    [TestCase('MWrapped', 'MWrapped,virtual')]
    procedure DirectivesOf(const pName, pExpected: string);
    /// <summary>NEGATIVE: a routine with no directives has a directives FIELD.</summary>
    /// <param name="pName">Routine name.</param>
    [Test]
    [TestCase('MPlain', 'MPlain')]
    [TestCase('FreePlain', 'FreePlain')]
    procedure PlainHasField(const pName: string);
    /// <summary>NEGATIVE: and it is empty, not null.</summary>
    /// <param name="pName">Routine name.</param>
    [Test]
    [TestCase('MPlain', 'MPlain')]
    [TestCase('FreePlain', 'FreePlain')]
    procedure PlainIsEmpty(const pName: string);
    /// <summary>CONTROL: modifiers is still exactly public.</summary>
    /// <param name="pName">Routine name.</param>
    [Test]
    [TestCase('MVirtual', 'MVirtual')]
    [TestCase('MAbstract', 'MAbstract')]
    [TestCase('MCombo', 'MCombo')]
    [TestCase('MPlain', 'MPlain')]
    [TestCase('MStdcall', 'MStdcall')]
    procedure ModifiersUnchanged(const pName: string);
    /// <summary>CONTROL: MMessage keeps its mirrored message in modifiers.</summary>
    [Test] procedure MessageKeepsMirroredModifier;
    /// <summary>CONTROL: the is_virtual field is present (presence before value).</summary>
    /// <param name="pName">Routine name.</param>
    [Test]
    [TestCase('MVirtual', 'MVirtual')]
    [TestCase('MDynamic', 'MDynamic')]
    [TestCase('MOverride', 'MOverride')]
    [TestCase('MAbstract', 'MAbstract')]
    [TestCase('MPlain', 'MPlain')]
    [TestCase('MStdcall', 'MStdcall')]
    procedure IsVirtualFieldPresent(const pName: string);
    /// <summary>CONTROL: is_virtual keeps its v12 value.</summary>
    /// <param name="pName">Routine name.</param>
    /// <param name="pExpected">Expected flag as true / false.</param>
    [Test]
    [TestCase('MVirtual', 'MVirtual,true')]
    [TestCase('MDynamic', 'MDynamic,true')]
    [TestCase('MOverride', 'MOverride,true')]
    [TestCase('MAbstract', 'MAbstract,true')]
    [TestCase('MPlain', 'MPlain,false')]
    [TestCase('MStdcall', 'MStdcall,false')]
    procedure IsVirtualValue(const pName, pExpected: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  FIXTURE = 'unit uDirs;'#10'interface'#10'type'#10'  TDirKit = class(TObject)'#10'  public'#10 +
    '    procedure MVirtual; virtual;'#10'    procedure MDynamic; dynamic;'#10'    procedure MOverride; override;'#10 +
    '    procedure MAbstract; virtual; abstract;'#10'    procedure MOverload(A: Integer); overload;'#10 +
    '    procedure MReintroduce; reintroduce;'#10'    procedure MFinal; virtual; final;'#10 +
    '    procedure MStatic; static;'#10'    procedure MAssembler; assembler;'#10'    procedure MExport; export;'#10 +
    '    procedure MInline; inline;'#10'    procedure MDeprecated; deprecated ''use MVirtual'';'#10 +
    '    procedure MPlatform; platform;'#10'    procedure MExperimental; experimental;'#10 +
    '    procedure MMessage(var Msg); message 1024;'#10'    procedure MStdcall; stdcall;'#10 +
    '    procedure MCdecl; cdecl;'#10'    procedure MPascal; pascal;'#10'    procedure MRegister; register;'#10 +
    '    procedure MSafecall; safecall;'#10'    procedure MWinapi; winapi;'#10'    procedure MVarargs; varargs;'#10 +
    '    procedure MCombo; virtual; overload; stdcall;'#10'    procedure MPlain;'#10'    procedure MWrapped;'#10 +
    '      virtual;'#10'  end;'#10'procedure FreeExternal; external ''kernel32.dll'' name ''Beep'';'#10 +
    'procedure FreePlain;'#10'implementation'#10'procedure FreePlain;'#10'begin'#10'end;'#10'end.'#10;

procedure TDLD2b2DirectivesInIndexTest.SetupFixture;
begin
  FOwned:= TObjectList<TJSONValue>.Create(True);
  FWork:= TDLWorkDir.New('d2b2directives');
  var Src: string:= FWork + '\fixture';
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(Src + '\uDirs.pas', FIXTURE);
  FDb:= FWork + '\dirs.sqlite';
  FIndexExit:= TDLEngine.Run(['index', Src, '--db', FDb], FWork).ExitCode;
end;

procedure TDLD2b2DirectivesInIndexTest.TearDownFixture;
begin
  FOwned.Free;
  TDLWorkDir.Drop(FWork);
end;

function TDLD2b2DirectivesInIndexTest.Sym(const pName: string): TJSONObject;
begin
  Result:= nil;
  var Raw: string:= TDLEngine.Run(['query', '--name', pName, '--exact', '--json', '--db', FDb], FWork).StdOut;
  var A: Integer:= Raw.IndexOf('[');
  if A < 0 then
    Exit;
  var Arr: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(A));
  if Arr is not TJSONArray then
  begin
    Arr.Free;
    Exit;
  end;
  FOwned.Add(Arr);
  for var V: TJSONValue in TJSONArray(Arr) do
    if V is TJSONObject then
    begin
      var K: string:= TJSONObject(V).GetValue<string>('kind', '');
      if (K = 'method') or (K = 'procedure') or (K = 'function') then
        Exit(TJSONObject(V));
    end;
end;

procedure TDLD2b2DirectivesInIndexTest.IndexExitsZero;
begin
  Assert.AreEqual(0, FIndexExit, 'exit');
end;

procedure TDLD2b2DirectivesInIndexTest.DirectivesOf(const pName, pExpected: string);
begin
  var S: TJSONObject:= Sym(pName);
  Assert.IsNotNull(S, pName + ' is not indexed');
  var Got: string:= (if S.GetValue('directives') = nil then 'FIELD-ABSENT' else S.GetValue<string>('directives', ''));
  Assert.AreEqual(pExpected, Got, pName + ' directives');
end;

procedure TDLD2b2DirectivesInIndexTest.PlainHasField(const pName: string);
begin
  var S: TJSONObject:= Sym(pName);
  Assert.IsNotNull(S, pName + ' is not indexed');
  Assert.IsNotNull(S.GetValue('directives'), 'the field must be emitted unconditionally, or the empty case cannot be told from a missing column');
end;

procedure TDLD2b2DirectivesInIndexTest.PlainIsEmpty(const pName: string);
begin
  var S: TJSONObject:= Sym(pName);
  Assert.IsNotNull(S, pName + ' is not indexed');
  var V: TJSONValue:= S.GetValue('directives');
  Assert.IsTrue((V <> nil) and (V is not TJSONNull) and (V.Value = ''), pName + ' directives must be EMPTY, not null');
end;

procedure TDLD2b2DirectivesInIndexTest.ModifiersUnchanged(const pName: string);
begin
  var S: TJSONObject:= Sym(pName);
  Assert.IsNotNull(S, pName + ' is not indexed');
  Assert.AreEqual('public', S.GetValue<string>('modifiers', '').Trim, pName + ' modifiers');
end;

procedure TDLD2b2DirectivesInIndexTest.MessageKeepsMirroredModifier;
begin
  var S: TJSONObject:= Sym('MMessage');
  Assert.IsNotNull(S, 'MMessage is not indexed');
  Assert.IsTrue(S.GetValue<string>('modifiers', '').Contains('message'), 'DeadCodeChecks depends on the mirrored message modifier');
end;

procedure TDLD2b2DirectivesInIndexTest.IsVirtualFieldPresent(const pName: string);
begin
  var S: TJSONObject:= Sym(pName);
  Assert.IsNotNull(S, pName + ' is not indexed');
  Assert.IsNotNull(S.GetValue('is_virtual'), 'absent means the is_virtual assertion measures nothing');
end;

procedure TDLD2b2DirectivesInIndexTest.IsVirtualValue(const pName, pExpected: string);
begin
  var S: TJSONObject:= Sym(pName);
  Assert.IsNotNull(S, pName + ' is not indexed');
  var V: TJSONValue:= S.GetValue('is_virtual');
  Assert.IsNotNull(V, 'is_virtual field absent');
  var Got: Boolean:= (V is TJSONTrue) or ((V is TJSONNumber) and (TJSONNumber(V).AsInt <> 0));
  Assert.AreEqual(SameText(pExpected, 'true'), Got, pName + ' is_virtual');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b2DirectivesInIndexTest);

end.
