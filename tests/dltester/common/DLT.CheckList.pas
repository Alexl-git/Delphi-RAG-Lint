unit DLT.CheckList;

/// <summary>Names every check linked into this tester without running one: `DLTester1.exe --list-checks FILE`.</summary>
/// <remarks>DLBattery.exe run --update-checks writes the lists of tests\dltester\checks from it, so a list can be made for an area whose tests cannot run
/// here (no BDE, no window). The names are those of the NUnit XML the driver reads: fixture name, dot, test or case name.</remarks>

interface

uses
  System.Classes,
  DUnitX.Extensibility,
  DUnitX.Filters;

type
  /// <summary>A filter that selects nothing and notes every test it is asked about.</summary>
  /// <remarks>DUnitX asks the filter for each test before it starts the first one; a fixture without a selected test is not set up.</remarks>
  TDLCheckLister = class(TTestFilter)
  strict private
    FRows: TStrings;
  protected
    /// <summary>Notes the test.</summary>
    /// <param name="pTest">A linked test.</param>
    /// <returns>False: it does not run.</returns>
    function Match(const pTest: ITest): Boolean; override;
  public
    /// <summary>Creates the filter.</summary>
    /// <param name="pRows">Takes the rows; the caller owns it and keeps it alive as long as the filter is installed.</param>
    constructor Create(pRows: TStrings);
    /// <summary>Handles `--list-checks FILE`.</summary>
    /// <param name="pExitCode">0 when the file was written, 1 when it could not be.</param>
    /// <returns>True when the command line asked for the list; the exe then ends with pExitCode.</returns>
    /// <remarks>The file is UTF-8, one row 'category TAB name' per category of a test, 'uncategorised' when it has none.</remarks>
    class function HandleCommandLine(out pExitCode: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework;

const
  SWITCH = '--list-checks';
  NO_CATEGORY = 'uncategorised';
  TAB = #9;

function TDLCheckLister.Match(const pTest: ITest): Boolean;
begin
  Result:= False;
  var Name: string:= pTest.Name;
  if not Name.StartsWith(pTest.Fixture.Name + '.', True) then Name:= pTest.Fixture.Name + '.' + Name;
  Name:= Name.Replace(TAB, ' ');
  if pTest.Categories.Count = 0 then FRows.Add(NO_CATEGORY + TAB + Name);
  for var C: string in pTest.Categories do FRows.Add(C + TAB + Name);
end;

constructor TDLCheckLister.Create(pRows: TStrings);
begin
  inherited Create;
  FRows:= pRows;
end;

class function TDLCheckLister.HandleCommandLine(out pExitCode: Integer): Boolean;
begin
  pExitCode:= 0;
  Result:= (ParamCount = 2) and SameText(ParamStr(1), SWITCH);
  if not Result then Exit;
  var Rows: TStringList:= TStringList.Create;
  try
    TDUnitX.Filter:= TDLCheckLister.Create(Rows);
    var Runner: ITestRunner:= TDUnitX.CreateRunner;
    Runner.UseRTTI:= True;
    Runner.Execute;
    TDUnitX.Filter:= nil;
    Rows.WriteBOM:= False;
    try
      Rows.SaveToFile(ParamStr(2), TEncoding.UTF8);
    except
      on E: EStreamError do
      begin
        System.Writeln(ErrOutput, SWITCH + ': ' + E.Message);
        pExitCode:= 1;
      end;
    end;
  finally
    Rows.Free;
  end;
end;

end.