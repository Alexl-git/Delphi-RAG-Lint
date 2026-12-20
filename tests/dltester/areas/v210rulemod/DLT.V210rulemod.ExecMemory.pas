unit DLT.V210rulemod.ExecMemory;

/// <summary>Tests of writable-executable-memory.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v210rulemod')]
  TDLV210ExecMemoryTest = class
  public
    /// <summary>Write and execute rights in one request are reported, by name or by value; one right alone and a variable are not.</summary>
    [Test] procedure HitsAndNegatives;
  end;

implementation

uses
  DLT.V210rulemod.Common;

// positive-control: writable-executable-memory
procedure TDLV210ExecMemoryTest.HitsAndNegatives;
begin
  TModernFixture.Check('writable-executable-memory', [
    'unit uFx;',
    'interface',
    'implementation',
    'uses Winapi.Windows;',
    'const',
    '  RWX = $40;',
    'procedure P(N: Cardinal; Q: Pointer; H: THandle; V: Cardinal);',
    'var',
    '  O: DWORD;',
    'begin',
    '  Q:= VirtualAlloc(nil, N, MEM_COMMIT, PAGE_EXECUTE_READWRITE);  // HIT',
    '  Q:= Winapi.Windows.VirtualAlloc(nil, N, MEM_COMMIT, RWX);  // HIT',
    '  Q:= VirtualAllocEx(H, nil, N, MEM_COMMIT, $40);  // HIT',
    '  VirtualProtect(Q, N, PAGE_EXECUTE_READWRITE, O);  // HIT',
    '  H:= CreateFileMapping(H, nil, PAGE_EXECUTE_WRITECOPY, 0, N, nil);  // HIT',
    '  Q:= mmap(nil, N, PROT_READ or PROT_WRITE or PROT_EXEC, MAP_PRIVATE, 0, 0);  // HIT',
    '  Q:= VirtualAlloc(nil, N, MEM_COMMIT, PAGE_READWRITE);',
    '  Q:= VirtualAlloc(nil, N, MEM_COMMIT, V);',
    '  VirtualProtect(Q, N, PAGE_EXECUTE_READ, O);',
    '  Q:= mmap(nil, N, PROT_READ or PROT_EXEC, MAP_PRIVATE, 0, 0);',
    'end;',
    'end.'], False, True);
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210ExecMemoryTest);

end.
