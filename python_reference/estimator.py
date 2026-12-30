import numpy as np, numba as nb
from source import rrc_t,NB,NBLK
# ---------- gain-step detector (total power, both signal+noise scale together) ----------
def gain_steps(r,sps):
    q=4*sps; p=np.abs(r[:len(r)//q*q].reshape(-1,q))**2; y=np.log(p.mean(1)); out=[]
    s=np.median(np.abs(np.diff(y)))/.6745/np.sqrt(2)
    def rec(a,b):
        n=b-a
        if n<24: return
        c=np.cumsum(y[a:b]); k=np.arange(8,n-8); d=c[k-1]/k-(c[-1]-c[k-1])/(n-k)
        z=np.abs(d)*np.sqrt(k*(n-k)/n)/s; i=np.argmax(z)
        if z[i]>6.5 and abs(d[i])>.15: j=a+k[i]; rec(a,j); out.append(j); rec(j,b)
    rec(0,len(y)); 
    fine=[]
    for j in out:
        a=max(0,(j-3)*q); b=min(len(r),(j+3)*q); w=np.abs(r[a:b])**2+1e-30; m1=np.exp(y[max(0,j-12):max(1,j-1)]).mean(); m2=np.exp(y[j+2:j+12]).mean() if j+2<len(y) else m1
        ll=np.cumsum(-np.log(m1)-w/m1)+ (lambda v:v[::-1].cumsum()[::-1])(-np.log(m2)-w/m2); fine.append(a+int(np.argmax(ll)))
    return fine
def fdelay(r,filt,tau):
    n=len(r); f=np.fft.fftfreq(n); return np.fft.ifft(np.fft.fft(r)*filt(f)*np.exp(2j*np.pi*f*tau))
def bounds(blk,steps,sps):
    a=blk*NB*sps; b=a+NB*sps; return [a]+[s for s in steps if a+8*sps<s<b-8*sps]+[b]
# ---------- PSK ----------
def em_psk(z,K,it=60):
    P=np.mean(np.abs(z)**2); A=np.sqrt(P*.8); N=P*.2; M=2*K
    ph=np.angle(np.mean((z*z if K==1 else -(z**4))))/M
    k=np.arange(len(z))-len(z)/2; fr=0.
    for i in range(it):
        v=z*np.exp(-1j*(ph+fr*k))
        if K==1: s=np.tanh(2*A*v.real/N)+0j
        else: g=np.sqrt(2)*A/N; s=(np.tanh(g*v.real)+1j*np.tanh(g*v.imag))/np.sqrt(2)
        c=v*np.conj(s); C=c.sum(); ph+=np.angle(C); A=np.abs(C)/len(z)
        fr+=np.clip(np.sum(k*(c*np.exp(-1j*np.angle(C))).imag)/max(np.sum(k*k)*A*A,1e-12)*A,-1e-4,1e-4) if i>5 else 0
        N=max(P-A*A,1e-6*P)
    n=len(z); return A*A/N*(1-1.5/n)-1/n
def psk(r,sps,K,alpha,steps):
    L=K*sps; h=rrc_t(np.arange(-12*L,12*L+1)/L,alpha); H=np.fft.fft(np.r_[h[12*L:],np.zeros(len(r)-len(h)),h[:12*L]]).real
    y=np.fft.ifft(np.fft.fft(r)*H)
    m=np.ones(len(y))
    for a,b in zip([0]+steps,steps+[len(r)]): m[a:b]=1/np.sqrt(np.mean(np.abs(y[a:b])**2))
    n=np.arange(len(y)); yn=y*m
    e=np.sum(np.abs(yn)**2*np.exp(-2j*np.pi*n/L)); tau=(-np.angle(e)/2/np.pi*L-L/2+L/2)%L-L/2   # offset from L/2
    if tau<-sps/2-1e-9 or tau>sps/2: pass
    def sample(f,tau):
        yy=np.fft.ifft(np.fft.fft(r*np.exp(-2j*np.pi*f*n))*H*np.exp(2j*np.pi*np.fft.fftfreq(len(r))*tau)); return yy[L//2::L]
    def cfo(z):
        zn=z*m[L//2::L]; x=zn**(2*K); Z=2**19; F=np.abs(np.fft.fft(x,Z)); fq=np.fft.fftfreq(Z); F[np.abs(fq)>.022*K*2*K]=0
        i=np.argmax(F); a,b,c=F[i-1],F[i],F[(i+1)%Z]; return (fq[i]+.5*(a-c)/(a-2*b+c)/Z)/(2*K)/L
    t0=((np.angle(e*1)/(-2*np.pi))*L - L/2 + L/2)
    t0=(t0-L/2+L/2)%L; t0=((t0-L/2)+L/2)%L-L/2
    f=cfo(sample(0,t0)); z=sample(f,t0); f+=cfo(z); z=sample(f,t0); ns=NB//K; out=[]
    for b in range(NBLK):
        bd=bounds(b,steps,sps); seg=[]
        for i,(u,v) in enumerate(zip(bd[:-1],bd[1:])):
            i0=int(np.ceil((u-L/2)/L))+(4 if i else 0); i1=int((v-L/2)/L)+1-(4 if i<len(bd)-2 else 0)
            if b==0 and i==0:i0=max(i0,3)
            if b==NBLK-1 and i==len(bd)-2:i1=min(i1,len(z)-3)
            if v-u<64*sps: continue
            q=z[i0:i1]; seg.append(q/np.sqrt(np.mean(np.abs(q)**2)))
        out.append(em_psk(np.concatenate(seg),K)/K)
    return np.array(out),t0,f
# ---------- PCM/FM : BCJR soft re-modulation EM ----------
@nb.njit(cache=True)
def viterbi40(cr,ci,Q,step,jp):
    n=cr.shape[0]; M=np.zeros(Q); bp=np.zeros((n,Q),np.int32); co=np.cos(2*np.pi*np.arange(Q)/Q); si=np.sin(2*np.pi*np.arange(Q)/Q)
    for k in range(n):
        T=np.full(Q,-1e18)
        for s in range(Q):
            for d in (-1,0,1):
                p=(s+d)%Q
                for u in range(2):
                    m=M[s]-jp*abs(d)+co[p]*cr[k,u]+si[p]*ci[k,u]; t=(p+step*u)%Q
                    if m>T[t]: T[t]=m; bp[k,t]=(s*2+u)*3+d+1
        M=T-T.max()
    b=np.zeros(n,np.int64); dr=np.zeros(n,np.int64); s=np.argmax(M)
    for k in range(n-1,-1,-1):
        v=bp[k,s]; dr[k]=v%3-1; v//=3; b[k]=v%2; s=v//2
    return b,dr,s
@nb.njit(cache=True)
def bcjr(mr,mi,g,S,step):
    # returns posterior mean of e^{j theta} per bit & tone: E[k,u]
    n=mr.shape[0]; G=np.zeros((n,S,2)); co=np.cos(2*np.pi*np.arange(S)/S); si=np.sin(2*np.pi*np.arange(S)/S)
    for k in range(n):
        for s in range(S):
            for u in range(2): G[k,s,u]=g*(co[s]*mr[k,u]+si[s]*mi[k,u])
        G[k]=np.exp(G[k]-G[k].max())
    al=np.ones((n+1,S))/S; be=np.ones((n+1,S))/S
    for k in range(n):
        al[k+1]=0
        for s in range(S):
            for u in range(2): al[k+1,(s+step*u)%S]+=al[k,s]*G[k,s,u]
        al[k+1]/=al[k+1].sum()
    E=np.zeros((n,2),np.complex128)
    for k in range(n-1,-1,-1):
        t=0.
        for s in range(S):
            v=0.
            for u in range(2):
                w=G[k,s,u]*be[k+1,(s+step*u)%S]; v+=w; p=al[k,s]*w; t+=p; E[k,u]+=p*(co[s]+1j*si[s])
            be[k,s]=v
        be[k]/=be[k].sum(); E[k]/=t
    return E
def fm(r,sps,steps,h=.7,W=.55):
    N=len(r); n=np.arange(N); nbit=NB*NBLK; m=np.ones(N)
    for a,b in zip([0]+steps,steps+[N]): m[a:b]=1/np.sqrt(np.mean(np.abs(r[a:b])**2))
    x=r*m; tn=(np.arange(sps)+.5)/sps; tone=np.exp(1j*np.pi*h*np.outer([-1,1],tn))  # 2 x sps
    fq=np.fft.fftfreq(N); X=np.fft.fft(x); lp=np.abs(fq)*sps<.8
    # coarse (tau,f): 3-bit non-coherent likelihood
    Pn=np.array([[int(c) for c in f'{i:03b}'] for i in range(8)]); sub=min(nbit,6000)
    def corr(tau,f,cnt=None):
        y=np.fft.ifft(X*lp*np.exp(2j*np.pi*fq*(tau+.5)))*np.exp(-2j*np.pi*f*n); return y.reshape(nbit,sps)[:cnt]@tone.conj().T, y
    def met(tau,f):
        c,_=corr(tau,f,sub); tot=0
        ph=np.exp(-1j*np.pi*h*np.array([-1,1])); q=[]
        for p in Pn: q.append(np.abs(c[:-2,p[0]]+c[1:-1,p[1]]*ph[p[0]]+c[2:,p[2]]*ph[p[0]]*ph[p[1]]))
        return np.max(q,0).__pow__(2).sum()
    ts=np.arange(-.5,.5,.125)*sps; fs=np.linspace(-.021,.021,9)/sps
    G=np.array([[met(t,f) for f in fs] for t in ts]); i,j=np.unravel_index(G.argmax(),G.shape); tau,f=ts[i],fs[j]
    for dt,df in ((sps/16,.0025/sps),(sps/32,.0012/sps),(sps/64,.0006/sps)):
        for _ in range(2):
            v=[met(tau-dt,f),met(tau,f),met(tau+dt,f)]; tau+=np.clip(.5*dt*(v[0]-v[2])/min(v[0]-2*v[1]+v[2],-1e-9),-dt,dt)
            v=[met(tau,f-df),met(tau,f),met(tau,f+df)]; f+=np.clip(.5*df*(v[0]-v[2])/min(v[0]-2*v[1]+v[2],-1e-9),-df,df)
    S=20; stp=int(round(h*S)); kk=np.arange(nbit)
    # hierarchical soft carrier/timing lock: coherent span grows 32 -> 128 -> 512 -> 1024 bits
    for Ls,nit in ((32,8),(128,8),(512,6),(1024,5)):
        ns=nbit//Ls; phi=np.zeros(ns); kc=np.arange(Ls)-(Ls-1)/2; A=None
        for it in range(nit):
            if it%2==0: c,_=corr(tau,f); c=(c*np.exp(1j*np.pi*h*kk)[:,None]).reshape(ns,Ls,2)
            if A is None: pw=(np.abs(c)**2).sum((1,2))/Ls; A=np.sqrt(.7*pw)/sps/1.1; N0=np.maximum(.3*pw/sps,1e-9)
            cc=c*np.exp(-1j*phi)[:,None,None]
            E=np.stack([bcjr(cc[i].real,cc[i].imag,2*A[i]/N0[i],S,stp) for i in range(ns)])
            dd=(cc*E.conj()); D=dd.sum(2); C=D.sum(1); A=np.maximum(np.abs(C)/(Ls*sps),1e-3); phi+=np.angle(C)
            # residual of the tone correlators gives N0 (both tones, soft)
            pt=np.abs(c[...,0])**2+np.abs(c[...,1])**2; rho=np.abs((tone[0]*tone[1].conj()).sum())**2/sps**2
            N0=np.maximum((pt.mean(1)-(A*sps)**2*(1+rho))/(2*sps),1e-3*A*A*sps)
            q=(dd*np.exp(-1j*np.angle(C))[:,None,None]).imag; wA=1/N0
            if it%2==1:
                f+=(wA*(q.sum(2)*kc).sum(1)).sum()/(wA*A*sps*(kc**2).sum()).sum()/2/np.pi/sps
                tau-=np.clip((wA*(q[...,1]-q[...,0]).sum(1)).sum()/(wA*A*sps*Ls).sum()/(np.pi*h/sps),-.05*sps,.05*sps)
    out=[]; bandb=np.abs(np.fft.fftfreq(NB*sps))*sps<W
    raw=np.fft.ifft(X*np.exp(2j*np.pi*fq*(tau+.5)))*np.exp(-2j*np.pi*f*n)
    for B in range(NBLK):
        sl=slice(B*NB*sps,(B+1)*NB*sps); v=raw[sl].copy(); bd=bounds(B,steps,sps); wt=np.ones(NB)
        if len(bd)>2:
            v=raw[sl]/m[sl]; vb=v
            for u,w_ in zip(bd[:-1],bd[1:]): v[u-sl.start:w_-sl.start]/=np.sqrt(np.mean(np.abs(v[u-sl.start:w_-sl.start])**2))
            # in-band power renormalisation is implicit (noise and signal share the gain)
            for u in bd[1:-1]: v[u-sl.start-2:u-sl.start+3]*=1
        kb=np.arange(NB); base=B*NB
        v=v*np.exp(1j*np.pi*h*(base+np.arange(NB*sps)//sps))
        # align trellis phase grid to S-state grid: absorb block start phase
        V=v.reshape(NB,sps)
        # undo the integer tilt at band-pass stage: work on untilted copy
        til=np.exp(-1j*np.pi*h*(base+np.arange(NB*sps)//sps)); Fv=np.fft.fft(v*til)
        vb=np.fft.ifft(Fv*bandb); Pb=np.mean(np.abs(vb)**2)
        A=np.sqrt(np.mean(np.abs(v)**2)*.6); N0=A*A*sps*.3; phi=0.; frq=0.; kc=kb-NB/2
        for it in range(14):
            rot=np.exp(-1j*(phi+frq*kc)); cc=(V@tone.conj().T)*rot[:,None]
            E=bcjr(cc.real,cc.imag,2*A/N0,S,stp)
            dd=(cc*E.conj()).sum(1); C=dd.sum(); phi+=np.angle(C); A=np.abs(C)/(NB*sps)
            frq+=np.sum(kc*(dd*np.exp(-1j*np.angle(C))).imag)/(A*sps*np.sum(kc*kc))
            sm=((E*np.exp(1j*(phi+frq*kc))[:,None])@tone).ravel()*til   # soft re-modulated waveform (untilted)
            sb=np.fft.ifft(np.fft.fft(sm)*bandb)
            eta=ETA(sps,h,W)
            nin=Pb-2*A*np.mean((vb*sb.conj()).real)+A*A*(np.mean(np.abs(sb)**2)+max(0,(1-np.mean(np.abs(sm)**2)))*eta)
            N0=max(nin,1e-7*Pb)/(bandb.mean())
        out.append(A*A*sps/N0)
    return np.array(out),tau,f
_e={}
def ETA(sps,h,W):
    # share of a decision-error waveform's power that is in band ~ share of the modulated signal in band
    k=(sps,h,W)
    if k not in _e:
        g=np.random.default_rng(0); b=g.integers(0,2,8192)*2-1; ph=np.pi*h*np.cumsum(np.repeat(b,sps))/sps; F=np.abs(np.fft.fft(np.exp(1j*ph)))**2; _e[k]=F[np.abs(np.fft.fftfreq(len(ph)))*sps<W].sum()/F.sum()
    return _e[k]
# ---------- profile-aware smoother ----------
def sig_db(db,mod):
    g=10**(np.asarray(db)/10); c={'BPSK':1.,'QPSK':2.,'PCMFM':.95}[mod]; infl=1+2.0*np.exp(-g/1.2)
    return 4.343*np.sqrt((c+2/g)/NB*infl)
def smooth(y,s,pen_c=7.,pen_l=3.):
    n=len(y); w=1/s**2; k=np.arange(n)
    best=[(0,None)]+[(1e18,None)]*n
    for j in range(1,n+1):
        for i in range(j):
            q=slice(i,j); W=w[q]; Y=y[q]; mu=(W*Y).sum()/W.sum(); c0=(W*(Y-mu)**2).sum()
            c=[(c0,('c',mu,0))]
            if j-i>=4:
                x=k[q]-(W*k[q]).sum()/W.sum(); b=(W*x*Y).sum()/(W*x*x).sum(); c.append((c0-b*b*(W*x*x).sum()+pen_l,('l',mu,b)))
            v,mm=min(c,key=lambda t:t[0]); v+=best[i][0]+(pen_c if i else 0)
            if v<best[j][0]: best[j]=(v,(i,mm))
    out=np.empty(n); se=np.empty(n); j=n
    while j>0:
        i,(t,mu,b)=best[j][1]; q=slice(i,j); W=w[q]; x=k[q]-(W*k[q]).sum()/W.sum(); out[q]=mu+b*x
        se[q]=np.sqrt(1/W.sum()+(x*x/(W*x*x).sum() if t=='l' else 0)); j=i
    return out,se
def estimate(r,mod,sps,alpha):
    r=np.asarray(r,np.complex128); st=gain_steps(r,sps); st.sort()
    e,tau,f=fm(r,sps,st) if mod=='PCMFM' else psk(r,sps,{'BPSK':1,'QPSK':2}[mod],alpha,st)
    raw=10*np.log10(np.clip(np.nan_to_num(e,nan=1.),.3,1e3)); s=sig_db(raw,mod); sm,se=smooth(raw,s); return dict(raw=raw,db=sm,sig=se,sraw=s,tau=tau,f=f,steps=st)
