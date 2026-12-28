unit DLT.V270fpharvb27.Rules;

/// <summary>2.7 FPHARV27-B: nil-comparison is silent when the operand is a dynamic array (`= nil` is its emptiness
/// test), middle-man is silent for a DUnitX [TestFixture] class, local-var-casing accepts the `l` prefix in a unit
/// whose locals wear it. A private class field without F is reported whatever the stack held before the call.</summary>
/// <remarks>Each rule has its true findings beside the silent shapes. The library index is a small one of the fixture's
/// own, so the machine's platform library is not read.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The three rules over one indexed folder.</summary>
  [TestFixture]
  [Category('v270fpharvb27')]
  TDLTV270FpHarvB27 = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V270FpHarvB27Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit;

const
  RULE_NIL    = 'nil-comparison';
  RULE_MIDDLE = 'middle-man';
  RULE_LOCAL  = 'local-var-casing';
  EOL = #13#10;

  { A line ending in S:x must be silent, one ending in F:x must fire. }
  NIL_SILENT: array[0..16] of string = ('param', 'open element', 'local', 'field', 'member of a record', 'alias', 'alias of an alias',
    'library alias', 'call', 'inline var', 'Result', 'array of a try', 'array of a finally', 'array of an except', 'array of a repeat',
    'array of a case else', 'array of an exception else');
  NIL_FIRES: array[0..8] of string = ('object', 'interface', 'pointer', 'event', 'field object', 'call of an object',
    'object behind an array name', 'object of a try behind an array name', 'name of an array and of a class');

  NIL_UNIT =
    'unit uNil;' + EOL +
    'interface' + EOL +
    'uses uLibTypes, uTwin;' + EOL +
    'type' + EOL +
    '  TRows = array of Integer;' + EOL +
    '  TRowsToo = TRows;' + EOL +
    '  IThing = interface' + EOL +
    '    procedure Go;' + EOL +
    '  end;' + EOL +
    '  TEvent = procedure(Sender: TObject) of object;' + EOL +
    '  TBinding = record' + EOL +
    '    Refs: TArray<string>;' + EOL +
    '  end;' + EOL +
    '  TBox = class' + EOL +
    '  private' + EOL +
    '    FItems: TArray<string>;' + EOL +
    '    FOwner: TObject;' + EOL +
    '  public' + EOL +
    '    function Names: TArray<string>;' + EOL +
    '    function Owner: TObject;' + EOL +
    '    procedure Run(const pList: TArray<string>; const pBind: TBinding);' + EOL +
    '  end;' + EOL +
    'implementation' + EOL +
    'function TBox.Names: TArray<string>;' + EOL +
    'begin' + EOL +
    '  Result := FItems;' + EOL +
    '  if Result = nil then Writeln(1); // S:Result' + EOL +
    'end;' + EOL +
    'function TBox.Owner: TObject;' + EOL +
    'begin' + EOL +
    '  Result := FOwner;' + EOL +
    'end;' + EOL +
    'procedure TBox.Run(const pList: TArray<string>; const pBind: TBinding);' + EOL +
    'var' + EOL +
    '  Rows: TRows;' + EOL +
    '  Again: TRowsToo;' + EOL +
    '  Lib: TLibBytes;' + EOL +
    '  Loc: array of Byte;' + EOL +
    '  Pairs: array of array of Byte;' + EOL +
    '  Obj: TObject;' + EOL +
    '  Intf: IThing;' + EOL +
    '  Ptr: Pointer;' + EOL +
    '  Ev: TEvent;' + EOL +
    '  Both: TTwin;' + EOL +
    'begin' + EOL +
    '  if pList = nil then Writeln(2); // S:param' + EOL +
    '  if Pairs = nil then Writeln(3); // S:open element' + EOL +
    '  if Loc <> nil then Writeln(4); // S:local' + EOL +
    '  if FItems <> nil then Writeln(5); // S:field' + EOL +
    '  if pBind.Refs = nil then Writeln(6); // S:member of a record' + EOL +
    '  if Rows = nil then Writeln(7); // S:alias' + EOL +
    '  if Again = nil then Writeln(8); // S:alias of an alias' + EOL +
    '  if Lib = nil then Writeln(9); // S:library alias' + EOL +
    '  if Names() = nil then Writeln(10); // S:call' + EOL +
    '  var Kept := Names();' + EOL +
    '  if Kept = nil then Writeln(11); // S:inline var' + EOL +
    '  if Obj = nil then Writeln(12); // F:object' + EOL +
    '  if Intf <> nil then Writeln(13); // F:interface' + EOL +
    '  if Ptr = nil then Writeln(14); // F:pointer' + EOL +
    '  if @Ev = nil then Writeln(15); // F:event' + EOL +
    '  if FOwner = nil then Writeln(16); // F:field object' + EOL +
    '  if Owner() = nil then Writeln(17); // F:call of an object' + EOL +
    '  begin' + EOL +
    '    var Rows: TObject := Obj;' + EOL +
    '    if Rows = nil then Writeln(18); // F:object behind an array name' + EOL +
    '  end;' + EOL +
    '  if Both = nil then Writeln(19); // F:name of an array and of a class' + EOL +
    '  try' + EOL +
    '    var Obj: TArray<string> := Names();' + EOL +
    '    if Obj = nil then Writeln(20); // S:array of a try' + EOL +
    '  finally' + EOL +
    '    var Obj: TArray<string> := Names();' + EOL +
    '    if Obj = nil then Writeln(21); // S:array of a finally' + EOL +
    '  end;' + EOL +
    '  try' + EOL +
    '    var Rows: TObject := FOwner;' + EOL +
    '    if Rows = nil then Writeln(22); // F:object of a try behind an array name' + EOL +
    '  except' + EOL +
    '    var Obj: TArray<string> := Names();' + EOL +
    '    if Obj = nil then Writeln(23); // S:array of an except' + EOL +
    '  end;' + EOL +
    '  repeat' + EOL +
    '    var Obj: TArray<string> := Names();' + EOL +
    '    if Obj = nil then Writeln(24); // S:array of a repeat' + EOL +
    '  until True;' + EOL +
    '  case Length(pList) of' + EOL +
    '    1: Writeln(25);' + EOL +
    '  else' + EOL +
    '    var Obj: TArray<string> := Names();' + EOL +
    '    if Obj = nil then Writeln(26); // S:array of a case else' + EOL +
    '  end;' + EOL +
    '  try' + EOL +
    '    Writeln(27);' + EOL +
    '  except' + EOL +
    '    on E: EAbort do Writeln(28);' + EOL +
    '  else' + EOL +
    '    var Obj: TArray<string> := Names();' + EOL +
    '    if Obj = nil then Writeln(29); // S:array of an exception else' + EOL +
    '  end;' + EOL +
    'end;' + EOL +
    'end.' + EOL;

  { TTwin: a class here, an array in uTwinToo. One name, two types: no proof of an array. }
  TWIN_UNIT = 'unit uTwin;' + EOL + 'interface' + EOL + 'type' + EOL + '  TTwin = class' + EOL + '  end;' + EOL + 'implementation' + EOL + 'end.' + EOL;
  TWIN_TOO_UNIT = 'unit uTwinToo;' + EOL + 'interface' + EOL + 'type' + EOL + '  TTwin = array of Integer;' + EOL + 'implementation' + EOL + 'end.' + EOL;
  LIB_UNIT = 'unit uLibTypes;' + EOL + 'interface' + EOL + 'type' + EOL + '  TLibBytes = array of Byte;' + EOL + 'implementation' + EOL + 'end.' + EOL;

  { %s: the attribute line of the class, %s: the class name }
  FORWARDER =
    'unit %0:s;' + EOL +
    'interface' + EOL +
    'type' + EOL +
    '  TRig%0:s = class' + EOL +
    '    procedure A;' + EOL +
    '    procedure B;' + EOL +
    '    procedure C;' + EOL +
    '  end;' + EOL +
    '  %1:s' + EOL +
    '  TUser%0:s = class' + EOL +
    '  private' + EOL +
    '    FRig: TRig%0:s;' + EOL +
    '  public' + EOL +
    '    procedure A;' + EOL +
    '    procedure B;' + EOL +
    '    procedure C;' + EOL +
    '  end;' + EOL +
    'implementation' + EOL +
    'procedure TRig%0:s.A; begin Writeln(1); end;' + EOL +
    'procedure TRig%0:s.B; begin Writeln(2); end;' + EOL +
    'procedure TRig%0:s.C; begin Writeln(3); end;' + EOL +
    'procedure TUser%0:s.A;' + EOL + 'begin' + EOL + '  FRig.A;' + EOL + 'end;' + EOL +
    'procedure TUser%0:s.B;' + EOL + 'begin' + EOL + '  FRig.B;' + EOL + 'end;' + EOL +
    'procedure TUser%0:s.C;' + EOL + 'begin' + EOL + '  FRig.C;' + EOL + 'end;' + EOL +
    'end.' + EOL;

  { Six of seven locals wear the l prefix. }
  HOUSE_UNIT =
    'unit uHouse;' + EOL + 'interface' + EOL + 'procedure Go;' + EOL + 'implementation' + EOL +
    'procedure Go;' + EOL + 'var' + EOL +
    '  lRow, lCount: Integer; // S:two in one declaration' + EOL +
    '  lName: string; // S:string' + EOL +
    '  lIds: TArray<string>; // S:array' + EOL +
    '  lDone: Boolean; // S:boolean' + EOL +
    '  lI: Integer; // S:short' + EOL +
    '  badName: string; // F:another lower-case name of the house unit' + EOL +
    'begin' + EOL + 'end;' + EOL + 'end.' + EOL;
  { One l name among PascalCase ones, and names that only start with the letter. }
  MIXED_UNIT =
    'unit uMixed;' + EOL + 'interface' + EOL + 'procedure Go;' + EOL + 'implementation' + EOL +
    'procedure Go;' + EOL + 'var' + EOL +
    '  Row: Integer;' + EOL +
    '  Name: string;' + EOL +
    '  Ids: TArray<string>;' + EOL +
    '  Done: Boolean;' + EOL +
    '  Size: Integer;' + EOL +
    '  lStray: Integer; // F:one l name in a PascalCase unit' + EOL +
    'begin' + EOL + 'end;' + EOL + 'end.' + EOL;
  LOWER_UNIT =
    'unit uLower;' + EOL + 'interface' + EOL + 'procedure Go;' + EOL + 'implementation' + EOL +
    'procedure Go;' + EOL + 'var' + EOL +
    '  line: Integer; // F:a word that starts with l' + EOL +
    '  list: string;' + EOL +
    '  last: string;' + EOL +
    '  left: Boolean;' + EOL +
    '  len: Integer;' + EOL +
    '  level: Integer;' + EOL +
    'begin' + EOL + 'end;' + EOL + 'end.' + EOL;
  { A class field without F, in a unit that declares no record. }
  FIELD_UNIT =
    'unit uField;' + EOL + 'interface' + EOL + 'type' + EOL + '  THolder = class' + EOL + '  private' + EOL + '    Total: Integer; // F:no prefix' + EOL +
    '  end;' + EOL + 'implementation' + EOL + 'end.' + EOL;
  LOCAL_SILENT: array[0..4] of string = ('two in one declaration', 'string', 'array', 'boolean', 'short');

{ True when pRule reports the line of pSource that ends in the comment tag pTag, in the file pUnit. A tag the source does
  not hold is an error of the fixture: a silent shape would pass on it. }
function FiresAt(const pFinds: TArray<TTwinFind>; const pUnit, pRule, pSource, pTag: string): Boolean;
begin
  var Lines: TArray<string>:= pSource.Replace(#13#10, #10).Split([#10]);
  var Line: Integer:= 0;
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].EndsWith('// ' + pTag) then Line:= I + 1;
  if Line = 0 then raise EArgumentException.Create('no line tagged ' + pTag);
  Result:= False;
  for var F: TTwinFind in TTwinKit.At(pFinds, pRule, Line) do
    if SameText(F.FileName, pUnit + '.pas') then Exit(True);
end;

procedure TDLTV270FpHarvB27.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v270fpharvb27');
  try
    Fx.Put('lib\uLibTypes.pas', LIB_UNIT);
    Fx.Put('src\uNil.pas', NIL_UNIT);
    Fx.Put('src\uTwin.pas', TWIN_UNIT);
    Fx.Put('src\uTwinToo.pas', TWIN_TOO_UNIT);
    Fx.Put('src\uFixture.pas', Format(FORWARDER, ['uFixture', '[TestFixture]']));
    Fx.Put('src\uPlain.pas', Format(FORWARDER, ['uPlain', '']));
    Fx.Put('src\uMarked.pas', Format(FORWARDER, ['uMarked', '[Weak]']));
    Fx.Put('src\uHouse.pas', HOUSE_UNIT);
    Fx.Put('src\uMixed.pas', MIXED_UNIT);
    Fx.Put('src\uLower.pas', LOWER_UNIT);
    Fx.Put('src\uField.pas', FIELD_UNIT);
    FRec.Add('library index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]).ExitCode = 0, 'the library index failed');
    FRec.Add('project index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.P('proj.sqlite')]).ExitCode = 0,
      'the project index failed');
    var All: string:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.P('proj.sqlite'), '--library-db', Fx.P('lib.sqlite'), '--no-reindex', '--enable',
      RULE_NIL + ',' + RULE_MIDDLE + ',' + RULE_LOCAL + ',field-name-prefix', '--json']).StdOut;
    var Finds: TArray<TTwinFind>:= TTwinKit.FindsOf(All);

    for var Shape: string in NIL_SILENT do
      FRec.Add('NEG nil-comparison: ' + Shape, not FiresAt(Finds, 'uNil', RULE_NIL, NIL_UNIT, 'S:' + Shape), 'fires on ' + Shape);
    for var Shape: string in NIL_FIRES do
      FRec.Add('PC nil-comparison: ' + Shape, FiresAt(Finds, 'uNil', RULE_NIL, NIL_UNIT, 'F:' + Shape), 'silent on ' + Shape);
    FRec.Add('NEG middle-man: a [TestFixture] class', not All.Contains('TUseruFixture forwards'), 'fires');
    FRec.Add('PC middle-man: the same class without the attribute', All.Contains('TUseruPlain forwards 3 of 3'), 'silent');
    FRec.Add('PC middle-man: the same class with another attribute', All.Contains('TUseruMarked forwards 3 of 3'), 'silent');
    for var Shape: string in LOCAL_SILENT do
      FRec.Add('NEG local-var-casing: ' + Shape, not FiresAt(Finds, 'uHouse', RULE_LOCAL, HOUSE_UNIT, 'S:' + Shape), 'fires on ' + Shape);
    FRec.Add('PC local-var-casing: badName in the house unit',
      FiresAt(Finds, 'uHouse', RULE_LOCAL, HOUSE_UNIT, 'F:another lower-case name of the house unit'), 'silent');
    FRec.Add('PC local-var-casing: lStray in a PascalCase unit', FiresAt(Finds, 'uMixed', RULE_LOCAL, MIXED_UNIT, 'F:one l name in a PascalCase unit'), 'silent');
    FRec.Add('PC local-var-casing: words that start with l', FiresAt(Finds, 'uLower', RULE_LOCAL, LOWER_UNIT, 'F:a word that starts with l'), 'silent');
    { NamingChecks read an uninitialised "inside a record" flag here: whether the rule spoke depended on the stack }
    FRec.Add('PC field-name-prefix: a private class field without F', FiresAt(Finds, 'uField', 'field-name-prefix', FIELD_UNIT, 'F:no prefix'), 'silent');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV270FpHarvB27.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV270FpHarvB27.V270FpHarvB27Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['library index exit 0', 'project index exit 0'];
  for var Shape: string in NIL_SILENT do Result:= Result + ['NEG nil-comparison: ' + Shape];
  for var Shape: string in NIL_FIRES do Result:= Result + ['PC nil-comparison: ' + Shape];
  Result:= Result + ['NEG middle-man: a [TestFixture] class', 'PC middle-man: the same class without the attribute',
    'PC middle-man: the same class with another attribute'];
  for var Shape: string in LOCAL_SILENT do Result:= Result + ['NEG local-var-casing: ' + Shape];
  Result:= Result + ['PC local-var-casing: badName in the house unit', 'PC local-var-casing: lStray in a PascalCase unit',
    'PC local-var-casing: words that start with l', 'PC field-name-prefix: a private class field without F'];
end;

initialization
  TC4Registry.Add('V270FpHarvB27Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV270FpHarvB27);

end.