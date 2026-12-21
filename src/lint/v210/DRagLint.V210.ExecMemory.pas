unit DRagLint.V210.ExecMemory;

{ Rule writable-executable-memory. One memory page that can be written and executed at the same time. }

interface

uses
  DRagLint.V210.BugShape.Support
  , DRagLint.V210.Modern.Support // dl:unit DRagLint.V210.Modern.Support accepted -- the shared category / severity consts of this rule family are declared once there
  ;

const
  /// <summary>Rule id: memory requested writable and executable at the same time.</summary>
  RULE_WRITABLE_EXECUTABLE = 'writable-executable-memory';

/// <summary>Finds VirtualAlloc, VirtualProtect, CreateFileMapping, mmap and mprotect calls that ask for write and execute
/// rights together.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One hit per call. Silent when the protection is a variable.</returns>
function CheckExecMemory(AUnit: TBugShapeUnit): TArray<TModernHit>;

implementation

uses
  System.SysUtils
  , System.Math
  , TreeSitter
  ;

type
  TMemoryCall = record
    Name    : string;
    ArgIndex: Integer;    { zero-based position of the protection }
  end;

const
  EXECUTE_READ_WRITE = $40;
  EXECUTE_WRITE_COPY = $80;
  MSG = '%s asks for memory that is writable and executable at once: an overflow into it can run as code. Write first, then ' +
    'switch the page to execute-read';
  MEMORY_CALLS: array[0..8] of TMemoryCall = (
    (Name: 'virtualalloc'; ArgIndex: 3),
    (Name: 'virtualallocex'; ArgIndex: 4),
    (Name: 'virtualprotect'; ArgIndex: 2),
    (Name: 'virtualprotectex'; ArgIndex: 3),
    (Name: 'createfilemapping'; ArgIndex: 2),
    (Name: 'createfilemappinga'; ArgIndex: 2),
    (Name: 'createfilemappingw'; ArgIndex: 2),
    (Name: 'mmap'; ArgIndex: 2),
    (Name: 'mprotect'; ArgIndex: 2));

function AsksForBoth(AUnit: TBugShapeUnit; const AProtection: TTSNode): Boolean;
var
  LValue: Extended;

  function Names(const ALowName: string): Boolean;
  begin
    Result:= TModern.CountName(AUnit, AProtection, ALowName) > 0;
  end;

begin
  if AProtection.IsNull then Exit(False);
  if Names('page_execute_readwrite') or Names('page_execute_writecopy') or (Names('prot_write') and Names('prot_exec')) then Exit(True);
  Result:= AUnit.ConstValue(AProtection, LValue) and (SameValue(LValue, EXECUTE_READ_WRITE) or SameValue(LValue, EXECUTE_WRITE_COPY));
end;

function CheckExecMemory(AUnit: TBugShapeUnit): TArray<TModernHit>;
begin
  Result:= nil;
  for var LCall: TTSNode in AUnit.Nodes('exprCall') do
  begin
    var LName: string:= TModern.CalledName(AUnit, LCall);
    for var LKnown: TMemoryCall in MEMORY_CALLS do
      if (LKnown.Name = LName) and AsksForBoth(AUnit, TBugShapeUnit.Arg(LCall, LKnown.ArgIndex)) then
        Result:= Result + [TModern.Hit(AUnit, RULE_WRITABLE_EXECUTABLE, PLATFORM_SEVERITY, LCall,
          Format(MSG, [AUnit.Text(LCall.ChildByField('entity'))]))];
  end;
end;

end.
