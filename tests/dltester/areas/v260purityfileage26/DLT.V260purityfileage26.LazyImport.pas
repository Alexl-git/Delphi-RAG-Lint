unit DLT.V260purityfileage26.LazyImport;

/// <summary>2.6 PURITYFILEAGE26: System.SysUtils.FileAge scored 'g' (writes global state) because a nested routine of
/// InternalGetFileNameFromSymLink binds an API address on first use: `if not Assigned(NTQueryObject) then
/// NTQueryObject:= GetProcAddress(GetModuleHandle('NTDLL.DLL'), 'NtQueryObject')`. The variable goes from nil to the
/// address of one named export, which every later call reads, so the write is a memo and no global effect; the calls in
/// it stay unproven ('?'), so such a routine is never effect-free. Positive controls keep 'g': another global in the
/// block, no guard, another variable's guard, an interface-section variable, a computed export name, a module
/// loaded on the spot, a variable also cleared, passed on or guarded round a plain function call, a routine that
/// writes a file's attributes or times through the Windows API, and one that simply writes a unit global.</summary>
/// <remarks>Category v260purityfileage26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The lazy-import purity exemption, with positive controls.</summary>
  [TestFixture]
  [Category('v260purityfileage26')]
  TDLTV260purityfileage26LazyImportTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, reads the summaries and runs both rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260purityfileage26Check(const pId: string);
  end;

implementation

uses
  DLT.V260purityfileage26.PurityFixture;

function Fixture: TPurityFixture;
const
  CSesc = 'side-effect-in-short-circuit';
begin
  Result.Area:= 'v260purityfileage26';
  Result.UnitName:= 'LiFx';
  Result.Source:= [
    'unit LiFx;',
    'interface',
    'type',
    '  TProc = function(H: THandle; P: Pointer): Integer; stdcall;',
    'var',
    '  GPub: TProc;',
    'function LinkName(const FileName: string; var Target: string): Boolean;',
    'function ScanIsCurrent(const FileName: string; var K: Integer): Boolean;',
    'function NilForm(H: THandle): Integer;',
    'function BlockForm(H: THandle): Integer;',
    'function OtherWrite(H: THandle): Integer;',
    'function NoGuard(H: THandle): Integer;',
    'function OtherGuard(H: THandle): Integer;',
    'function PubVar(H: THandle): Integer;',
    'function NameVar(H: THandle; const N: string): Integer;',
    'function LoadsDll(H: THandle): Integer;',
    'function Cleared(H: THandle): Integer;',
    'function PassedOn(H: THandle): Integer;',
    'function PlainCall(H: THandle): Integer;',
    'function ElseBranch(H: THandle): Integer;',
    'function MakeWritable(const FileName: string): Boolean;',
    'function StampTime(H: THandle; const T: TFileTime): Boolean;',
    'function Bump: Integer;',
    'function WOther(H: THandle; var K: Integer): Boolean;',
    'function WBump(var K: Integer): Boolean;',
    'procedure Run(Ok: Boolean; H: THandle);',
    'implementation',
    'uses Winapi.Windows;',
    'var',
    '  NTQueryObject: TProc;',
    '  GNil, GBlock, GOtherW, GNoGuard, GGuarded, GName, GLoad, GCleared, GPassed, GPlain, GElse: TProc;',
    '  GCount: Integer;',
    'function LinkName(const FileName: string; var Target: string): Boolean;',
    '  function FromHandle(H: THandle; var Name: string): Boolean;',
    '    function ObjectName(H: THandle): string;',
    '    begin',
    '      Result:= '''';',
    '      if not Assigned(NTQueryObject) then',
    '        NTQueryObject := GetProcAddress(GetModuleHandle(''NTDLL.DLL''), ''NtQueryObject''); // Do not localize',
    '      if not Assigned(NTQUeryObject) then',
    '        Exit;',
    '      if NtQueryObject(H, nil) = 0 then Result:= ''x'';',
    '    end;',
    '  begin',
    '    Name:= ObjectName(H);',
    '    Result:= Name <> '''';',
    '  end;',
    'begin',
    '  Result:= FromHandle(0, Target);',
    'end;',
    'function ScanIsCurrent(const FileName: string; var K: Integer): Boolean;',
    'var',
    '  T: string;',
    'begin',
    '  K:= 1;',
    '  Result:= LinkName(FileName, T);',
    'end;',
    'function NilForm(H: THandle): Integer;',
    'begin',
    '  if GNil = nil then GNil:= GetProcAddress(GetModuleHandle(kernel32), ''A'');',
    '  Result:= GNil(H, nil);',
    'end;',
    'function BlockForm(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GBlock) then',
    '  begin',
    '    GBlock:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    '  end;',
    '  Result:= GBlock(H, nil);',
    'end;',
    'function OtherWrite(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GOtherW) then',
    '  begin',
    '    GOtherW:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    '    GCount:= GCount + 1;',
    '  end;',
    '  Result:= GOtherW(H, nil);',
    'end;',
    'function NoGuard(H: THandle): Integer;',
    'begin',
    '  GNoGuard:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    '  Result:= GNoGuard(H, nil);',
    'end;',
    'function OtherGuard(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GNil) then GGuarded:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    '  Result:= GGuarded(H, nil);',
    'end;',
    'function PubVar(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GPub) then GPub:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    '  Result:= GPub(H, nil);',
    'end;',
    'function NameVar(H: THandle; const N: string): Integer;',
    'begin',
    '  if not Assigned(GName) then GName:= GetProcAddress(GetModuleHandle(''a.dll''), PChar(N));',
    '  Result:= GName(H, nil);',
    'end;',
    'function LoadsDll(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GLoad) then GLoad:= GetProcAddress(LoadLibrary(''a.dll''), ''A'');',
    '  Result:= GLoad(H, nil);',
    'end;',
    'function Cleared(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GCleared) then GCleared:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    '  Result:= GCleared(H, nil);',
    '  GCleared:= nil;',
    'end;',
    'procedure Swap(var P: TProc);',
    'begin',
    '  P:= nil;',
    'end;',
    'function PassedOn(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GPassed) then GPassed:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    '  Result:= GPassed(H, nil);',
    '  Swap(GPassed);',
    'end;',
    'function MakeProc: TProc;',
    'begin',
    '  Result:= nil;',
    'end;',
    'function PlainCall(H: THandle): Integer;',
    'begin',
    '  if not Assigned(GPlain) then GPlain:= MakeProc();',
    '  Result:= GPlain(H, nil);',
    'end;',
    'function ElseBranch(H: THandle): Integer;',
    'begin',
    '  Result:= 0;',
    '  if not Assigned(GElse) then Result:= 1 else GElse:= GetProcAddress(GetModuleHandle(''a.dll''), ''A'');',
    'end;',
    'function MakeWritable(const FileName: string): Boolean;',
    'var',
    '  T: string;',
    'begin',
    '  Result:= LinkName(FileName, T) and SetFileAttributes(PChar(T), 0);',
    'end;',
    'function StampTime(H: THandle; const T: TFileTime): Boolean;',
    'var',
    '  N: string;',
    'begin',
    '  Result:= LinkName('''', N) and Winapi.Windows.SetFileTime(H, nil, nil, @T);',
    'end;',
    'function Bump: Integer;',
    'begin',
    '  GCount:= GCount + 1;',
    '  Result:= GCount;',
    'end;',
    'function WOther(H: THandle; var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= OtherWrite(H) = 0;',
    'end;',
    'function WBump(var K: Integer): Boolean;',
    'begin',
    '  K:= 1;',
    '  Result:= Bump > 3;',
    'end;',
    'procedure Run(Ok: Boolean; H: THandle);',
    'var',
    '  X: Integer;',
    'begin',
    '  X:= 0;',
    '  if Ok and ScanIsCurrent(''a'', X) then X:= 1;',
    '  if Ok and WOther(H, X) then X:= 2;',
    '  if Ok and WBump(X) then X:= 3;',
    '  if X > 0 then X:= 0;',
    'end;',
    'end.'];
  Result.Sums:= [
    ['sum_nested_import_no_g', 'ObjectName', '-g'],
    ['sum_nested_import_stays_unproven', 'ObjectName', '+?'],
    ['sum_symlink_no_g', 'LinkName', '-g'],
    ['sum_scan_is_current_no_g', 'ScanIsCurrent', '-g'],
    ['sum_scan_is_current_stays_unproven', 'ScanIsCurrent', '+?'],
    ['sum_nil_form_no_g', 'NilForm', '-g'],
    ['sum_block_form_no_g', 'BlockForm', '-g'],
    ['sum_block_form_stays_unproven', 'BlockForm', '+?'],
    ['sum_other_write_in_block_g', 'OtherWrite', '+g'],
    ['sum_no_guard_g', 'NoGuard', '+g'],
    ['sum_guard_of_other_var_g', 'OtherGuard', '+g'],
    ['sum_interface_var_g', 'PubVar', '+g'],
    ['sum_computed_name_g', 'NameVar', '+g'],
    ['sum_loads_library_g', 'LoadsDll', '+g'],
    ['sum_cleared_g', 'Cleared', '+g'],
    ['sum_passed_on_g', 'PassedOn', '+g'],
    ['sum_plain_call_g', 'PlainCall', '+g'],
    ['sum_else_branch_g', 'ElseBranch', '+g'],
    ['sum_symlink_then_set_attributes_g', 'MakeWritable', '+g'],
    ['sum_symlink_then_set_time_g', 'StampTime', '+g'],
    ['sum_unit_global_writer_g', 'Bump', '+g']];
  Result.Cases:= [
    ['sesc_scan_is_current_silent', CSesc, 'Ok and ScanIsCurrent(', '0'],
    ['sesc_other_write_fires', CSesc, 'Ok and WOther(', '1'],
    ['sesc_unit_global_writer_fires', CSesc, 'Ok and WBump(', '1']];
end;

procedure TDLTV260purityfileage26LazyImportTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunPurityFixture(FRec, Fixture);
end;

procedure TDLTV260purityfileage26LazyImportTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260purityfileage26LazyImportTest.V260purityfileage26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260purityfileage26Check', PurityFixtureIds(Fixture));
  TDUnitX.RegisterTestFixture(TDLTV260purityfileage26LazyImportTest);

end.