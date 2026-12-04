unit DLT.T2a1.AddrOfIsADefinition;

/// <summary>`@Buf[0]` handed to a filling API is a possible write, not a read: no used-before-assignment.</summary>
/// <remarks>Twin of tests\autotest\run_addr_of_is_a_definition.ps1 (5 checks -> 5 tests, same expectations):
/// A3 the address-of case is silent; A1/A2/A4 element-wise assignment stays silent; A5 a never-assigned array
/// IS still reported (positive control). Category t2a1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Json;

type
  /// <summary>run_addr_of_is_a_definition.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a1')]
  TDLT2a1AddrOfIsADefinitionTest = class
  strict private
    FWork: string;
    FLines: TArray<string>;
    FFs: TDLFindings;
    function InProc(const pName: string): Boolean;
  public
    /// <summary>Writes the fixture and lints it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A3 @Buf[0] is not a read.</summary>
    [Test] procedure A3AddressOfIsNotARead;
    /// <summary>A1 assigned in a for, read in a later for.</summary>
    [Test] procedure A1ElementWiseLoops;
    /// <summary>A2 straight-line element assignment.</summary>
    [Test] procedure A2StraightLine;
    /// <summary>A4 SetLength + element-wise on a dynamic array.</summary>
    [Test] procedure A4DynamicArray;
    /// <summary>A5 CONTROL never assigned IS reported.</summary>
    [Test] procedure A5ControlNeverAssignedIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.T2a1;

const
  FIXTURE = '''
unit uAddrOf;
interface
procedure A1;
procedure A2;
procedure A3;
procedure A4;
procedure A5;
implementation
uses Winapi.Windows, System.SysUtils;
{ Element-wise assignment in one loop, read in a later one. Never broken. }
procedure A1;
var
  Arr: array[0..2] of Integer;
  I, S: Integer;
begin
  for I := 0 to 2 do
    Arr[I] := I;
  S := 0;
  for I := 0 to 2 do
    S := S + Arr[I];
  Writeln(S);
end;
{ Straight-line element assignment. Never broken. }
procedure A2;
var
  Arr: array[0..1] of Integer;
begin
  Arr[0] := 1;
  Arr[1] := 2;
  Writeln(Arr[0] + Arr[1]);
end;
{ THE DEFECT: address-of the first element, handed to a filling API. }
procedure A3;
var
  Buf: array[0..15] of AnsiChar;
  N: Integer;
begin
  N := GetModuleFileNameA(0, @Buf[0], Length(Buf));
  Writeln(N);
  Writeln(Buf[0]);
end;
{ Dynamic array via SetLength then element-wise. Never broken. }
procedure A4;
var
  Dyn: TArray<Integer>;
  I: Integer;
begin
  SetLength(Dyn, 3);
  for I := 0 to 2 do
    Dyn[I] := I;
  Writeln(Dyn[0]);
end;
{ GENUINELY unsafe -- never assigned at all. The positive control. }
procedure A5;
var
  Arr: array[0..2] of Integer;
begin
  Writeln(Arr[0]);
end;
end.
''';

function TDLT2a1AddrOfIsADefinitionTest.InProc(const pName: string): Boolean;
begin
  Result:= TT2a1.HasIn(FFs, FLines, pName, 'used-before-assignment');
end;

procedure TDLT2a1AddrOfIsADefinitionTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a1addrof');
  var Pas: string:= TPath.Combine(FWork, 'uAddrOf.pas');
  TT2a1.Put(Pas, FIXTURE);
  FLines:= TT2a1.GetLines(Pas);
  FFs:= TT2a1.LintJson(Pas, FWork, []);
end;

procedure TDLT2a1AddrOfIsADefinitionTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a1AddrOfIsADefinitionTest.A3AddressOfIsNotARead;
begin
  Assert.IsFalse(InProc('A3'), 'A3: @Buf[0] handed to a filling API is NOT used-before-assignment; findings=' + FFs.Summary);
end;

procedure TDLT2a1AddrOfIsADefinitionTest.A1ElementWiseLoops;
begin
  Assert.IsFalse(InProc('A1'), 'A1: assigned in a for, read in a later for');
end;

procedure TDLT2a1AddrOfIsADefinitionTest.A2StraightLine;
begin
  Assert.IsFalse(InProc('A2'), 'A2: straight-line element assignment');
end;

procedure TDLT2a1AddrOfIsADefinitionTest.A4DynamicArray;
begin
  Assert.IsFalse(InProc('A4'), 'A4: SetLength + element-wise on a dynamic array');
end;

procedure TDLT2a1AddrOfIsADefinitionTest.A5ControlNeverAssignedIsReported;
begin
  Assert.IsTrue(InProc('A5'), 'A5: never assigned at all IS reported (the control failed, so every silence above proves nothing); findings=' + FFs.Summary);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a1AddrOfIsADefinitionTest);

end.
