unit Insprslt;
interface
type
  REWClassConv = record
    CharClass: Integer;
    SampCorr: Integer;
  end;
  PREWClassConv = ^REWClassConv;
const
  EWclassconv: array [0 .. 1] of REWClassConv = ((CharClass: 1; SampCorr: 0), (CharClass: 2; SampCorr: 1));
implementation
end.
