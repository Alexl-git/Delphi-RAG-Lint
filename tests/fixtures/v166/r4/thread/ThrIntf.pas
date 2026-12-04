unit ThrIntf;

{ Fixture v166 R4: IWorker is singleton-per-thread, ISession transient, IConfig singleton. }

interface

type
  IWorker = interface
    procedure Work;
  end;

  ISession = interface
    procedure Touch;
  end;

  IConfig = interface
    procedure Load;
  end;

implementation

end.