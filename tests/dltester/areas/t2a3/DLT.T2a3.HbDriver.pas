unit DLT.T2a3.HbDriver;

/// <summary>In-process port of tests\fixtures\happens-before\solve-driver\SolveDriver.dpr for the check-init twins: the
/// same call the compiled driver makes (CheckInit, HbAnswerJson, HbExitCode) with budget.ms zeroed (--stable).</summary>
/// <remarks>Not thread-safe (clears the shared parse cache after each call). Category t2a3.</remarks>

interface

type
  /// <summary>The compiled SolveDriver, run in this process.</summary>
  TDLHbDriver = class
  public
    /// <summary>Asks the solver exactly as `SolveDriver --db D --target T [--max-routines N] --stable` does.</summary>
    /// <param name="pDb">Project database of the staged fixture.</param>
    /// <param name="pTarget">Target QName.</param>
    /// <param name="pMax">--max-routines value, 0 = not passed.</param>
    /// <param name="pCode">Out: HbExitCode of the answer (0 SET, 1 otherwise).</param>
    /// <returns>The answer JSON, trimmed.</returns>
    /// <remarks>An unknown or ambiguous target raises EHbUsage out of CheckInit, as the compiled driver's exit 2.</remarks>
    class function Answer(const pDb, pTarget: string; pMax: Integer; out pCode: Integer): string;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Query.HappensBefore,
  DRagLint.Query.HappensBefore.Render,
  DRagLint.Query.HappensBefore.Types;

class function TDLHbDriver.Answer(const pDb, pTarget: string; pMax: Integer; out pCode: Integer): string;
begin
  var Opts: THbOptions:= Default(THbOptions);
  if pMax > 0 then
    Opts.MaxRoutines:= pMax;
  try
    var A:= CheckInit(pDb, pTarget, '', Opts);
    A.Budget.Ms:= 0;
    Result:= HbAnswerJson(A).Trim;
    pCode:= HbExitCode(A);
  finally
    TAstParseCache.Clear;
  end;
end;

end.
