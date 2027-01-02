unit DRagLint.Query.Flow.Types;

{ 2.7 -- the rows of `drag-lint flow`: one link says that a routine can start another one, by a direct call or by a
  run-time link (a window message, a timer, a call through an event property). }

interface

type
  /// <summary>How one routine starts another.</summary>
  /// <remarks>fkForm, fkThread, fkData: a library call on a form, a thread or a dataset runs a handler or a method of the
  /// project.</remarks>
  TFlowKind = (fkCall, fkMessage, fkTimer, fkEvent, fkForm, fkThread, fkData);

  /// <summary>How sure a link is.</summary>
  /// <remarks>fcUnknown: the target is only known at run time, or there is none; the link then has no TargetId and Note
  /// says why.</remarks>
  TFlowConfidence = (fcHigh, fcMedium, fcLow, fcUnknown);

  /// <summary>When the target runs, seen from the routine that starts it.</summary>
  /// <remarks>ftInside: before the statement ends. ftThread: at the same time, on another thread. ftPosted: after the routine
  /// returned to the message loop. ftDelayed: when a timer elapsed.</remarks>
  TFlowTime = (ftInside, ftThread, ftPosted, ftDelayed);

  /// <summary>One link that leaves a routine.</summary>
  TFlowLink = record
    Kind: TFlowKind;
    Confidence: TFlowConfidence;
    Time: TFlowTime;
    /// <summary>Symbol id of the routine that runs; 0 = not known, see Note.</summary>
    TargetId: Int64;
    /// <summary>Qualified name of the target; the name as written when TargetId is 0.</summary>
    Target: string;
    /// <summary>The place in the starting routine, 1-based.</summary>
    Line: Integer;
    Col: Integer;
    /// <summary>What carries the link: the message as written, the timer, the event property; '' for a call.</summary>
    Via: string;
    /// <summary>Constant delay of a timer in milliseconds; -1 = none or not constant.</summary>
    DelayMs: Int64;
    /// <summary>The nearest condition around the place, shortened; '' when there is none.</summary>
    Condition: string;
    /// <summary>One short remark for the reader; '' when there is nothing to add.</summary>
    Note: string;
    /// <summary>How many places of the routine start the same target the same way.</summary>
    Sites: Integer;
    /// <summary>This row only counts the candidates that are not listed.</summary>
    IsRest: Boolean;
    /// <summary>A guess: low confidence, or the count of more such links.</summary>
    /// <returns>True for a link that belongs apart from the sure ones.</returns>
    function IsCandidate: Boolean;
    /// <summary>A link with every field empty.</summary>
    /// <param name="AKind">The kind.</param>
    /// <param name="AConfidence">The confidence.</param>
    /// <returns>Sites = 1, DelayMs = -1.</returns>
    class function Make(AKind: TFlowKind; AConfidence: TFlowConfidence): TFlowLink; static;
  end;

  /// <summary>What starts a handler without a call in the project: an event of a component, or a message of Windows.</summary>
  TFlowOrigin = record
    /// <summary>fkTimer for an OnTimer event, fkMessage for a message method, else fkEvent.</summary>
    Kind: TFlowKind;
    /// <summary>`TfrmMain.tmrAuto.OnTimer`, or the message as the method declares it.</summary>
    Name: string;
    /// <summary>Symbol id of the handler.</summary>
    HandlerId: Int64;
    /// <summary>Form file or unit that assigns the handler; '' when the index has no rows for the form file.</summary>
    Path: string;
    /// <summary>Line there; 0 = not known.</summary>
    Line: Integer;
    /// <summary>Interval of a timer of a form file in milliseconds; -1 = no such timer.</summary>
    DelayMs: Int64;
    /// <summary>One short remark; '' when there is nothing to add.</summary>
    Note: string;
  end;

  /// <summary>What a routine starts outside the project; it has no link of its own.</summary>
  TFlowOutside = record
    /// <summary>Called names the project does not declare, as written, each once.</summary>
    LibraryCalls: TArray<string>;
    /// <summary>Messages with a known window for which the project declares no handler, each once.</summary>
    Messages: TArray<string>;
    /// <summary>Adds a name to a list that does not hold it yet, in any case.</summary>
    /// <param name="AList">LibraryCalls or Messages.</param>
    /// <param name="AName">The name.</param>
    class procedure Add(var AList: TArray<string>; const AName: string); static;
  end;

const
  /// <summary>The words of the kinds in text and JSON.</summary>
  FLOW_KIND_NAMES: array[TFlowKind] of string = ('call', 'message', 'timer', 'event', 'form', 'thread', 'data');
  /// <summary>The words of the confidences in text and JSON.</summary>
  FLOW_CONFIDENCE_NAMES: array[TFlowConfidence] of string = ('high', 'medium', 'low', 'unknown');
  /// <summary>The words of the times in JSON.</summary>
  FLOW_TIME_NAMES: array[TFlowTime] of string = ('inside', 'thread', 'posted', 'delayed');
  /// <summary>DelayMs of a link without a constant delay.</summary>
  FLOW_NO_DELAY = -1;

implementation

uses
  System.StrUtils
  ;

class function TFlowLink.Make(AKind: TFlowKind; AConfidence: TFlowConfidence): TFlowLink;
begin
  Result:= Default(TFlowLink);
  Result.Kind:= AKind;
  Result.Confidence:= AConfidence;
  Result.DelayMs:= FLOW_NO_DELAY;
  Result.Sites:= 1;
end;

function TFlowLink.IsCandidate: Boolean;
begin
  Result:= IsRest or (Confidence = fcLow);
end;

class procedure TFlowOutside.Add(var AList: TArray<string>; const AName: string);
begin
  if not MatchText(AName, AList) then AList:= AList + [AName];
end;

end.
