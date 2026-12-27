unit DRagLint.V210.RecordBytes;

{ Rule raw-record-write: a record written as plain bytes although it has holes or holds pointers. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  , DRagLint.V210.RecordFacts
  ;

const
  /// <summary>Rule id: a record with holes or pointers written to a file, stream, pipe or socket.</summary>
  RULE_RAW_RECORD_WRITE = 'raw-record-write';

/// <summary>Finds a write of `SizeOf(record)` bytes where the record is not packed and has alignment holes, or holds
/// pointers.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <param name="ATypes">The type reader.</param>
/// <returns>One finding per call of a known write routine whose byte count is SizeOf(record), also times a number. Silent for a record type the project does not declare and for a
/// hole that exists on one platform only.</returns>
function CheckRawRecordWrite(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , TreeSitter
  , DRagLint.V151.CMP.Support
  ;

const
  WRITERS: array[0..9] of string = ('write', 'writebuffer', 'writedata', 'blockwrite', 'filewrite', 'writefile', 'sendbuf',
    'sendbuffer', 'transactnamedpipe', 'callnamedpipe');
  MSG_HOLE = 'Record %s is not packed and has %s: the bytes written there are random, and the layout changes with the compiler ' +
    'options. Declare it packed or write it field by field';
  MSG_POINTER = 'Record %s is written as raw bytes, but %s holds only a pointer: the value itself is not written, and the pointer ' +
    'means nothing to the reader. Write the fields one by one';
  LAST_COUNT_ARG = 2;
  N_CALL = 'exprCall';
  F_ENTITY = 'entity';

{ The SizeOf(..) call that is the byte count of a write: the second or third argument, alone or times a number. A null node for
  any other count; SizeOf(T) - .. leaves a part of the record out. }
function ByteCount(AUnit: TBugShapeUnit; const ACall: TTSNode): TTSNode;
begin
  for var I: Integer:= 1 to Min(TBugShapeUnit.ArgCount(ACall) - 1, LAST_COUNT_ARG) do
  begin
    var LArg: TTSNode:= TBugShapeUnit.Strip(TBugShapeUnit.Arg(ACall, I));
    if LArg.NodeType = 'exprDot' then Continue;  { Write(F, TObject(P + SizeOf(T)).ClassName) writes a text }
    if (LArg.NodeType = 'exprBinary') and (TBugShapeUnit.Op(LArg) <> 'kMul') then Continue;
    for var LCall: TTSNode in NodesBelow(LArg, N_CALL) do
      if (AUnit.Key(LCall.ChildByField(F_ENTITY)) = 'sizeof') and (TBugShapeUnit.ArgCount(LCall) = 1) then Exit(LCall);
  end;
  Result:= Default(TTSNode);
end;

{ Record a SizeOf(..) call names: a type name, a variable, or a dereferenced typed pointer. }
function SizedRecord(AUnit: TBugShapeUnit; ATypes: TTypeFactReader; const ASizeOf: TTSNode; out AName: string): TRecordFacts;
begin
  var LArg: TTSNode:= TBugShapeUnit.Arg(ASizeOf, 0);
  AName:= if LArg.NodeType = 'exprUnary' then ATypes.Pointee(AUnit.TypeOf(LArg.ChildByField('operand'))) else AUnit.TypeOf(LArg);
  if AName = '' then AName:= CmpLeaf(AUnit.Text(LArg));
  Result:= ATypes.RecordOf(AName);
end;

function CheckRawRecordWrite(AUnit: TBugShapeUnit; ATypes: TTypeFactReader): TArray<TLintFinding>;
var
  LName: string;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes(N_CALL) do
  begin
    if (TBugShapeUnit.ArgCount(LCall) <= 1) or not MatchStr(CmpLeaf(AUnit.Key(LCall.ChildByField(F_ENTITY))), WRITERS) then Continue;
    var LSizeOf: TTSNode:= ByteCount(AUnit, LCall);
    if LSizeOf.IsNull then Continue;
    var LFacts: TRecordFacts:= SizedRecord(AUnit, ATypes, LSizeOf, LName);
    if not LFacts.Found then Continue;
    var LPointer: string:= if LFacts.TextField <> '' then LFacts.TextField else LFacts.PointerField;
    if LPointer <> '' then
      Result:= Result + [AUnit.Finding(RULE_RAW_RECORD_WRITE, LCall, Format(MSG_POINTER, [LName, LPointer]))]
    else if LFacts.Hole <> '' then
      Result:= Result + [AUnit.Finding(RULE_RAW_RECORD_WRITE, LCall, Format(MSG_HOLE, [LName, LFacts.Hole]))];
  end;
end;

end.
