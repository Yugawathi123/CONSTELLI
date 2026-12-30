"""Signal source: BPSK / QPSK (RRC) and PCM/FM (CPFSK h=0.7, NRZ, no premod filter - ASSUMPTION)."""
import numpy as np
from scipy.signal import firwin, fftconvolve
NB=1024; NBLK=20
def rrc_t(t,a):
    t=np.asarray(t,float); out=np.empty_like(t)
    z=np.abs(t)<1e-8; s=np.abs(np.abs(4*a*t)-1)<1e-6; g=~(z|s); x=t[g]
    out[g]=(np.sin(np.pi*x*(1-a))+4*a*x*np.cos(np.pi*x*(1+a)))/(np.pi*x*(1-(4*a*x)**2))
    out[z]=1-a+4*a/np.pi
    out[s]=a/np.sqrt(2)*((1+2/np.pi)*np.sin(np.pi/4/a)+(1-2/np.pi)*np.cos(np.pi/4/a))
    return out
def profile(kind,rng):
    if kind=='const': return np.full(NBLK,rng.uniform(2,20))
    if kind=='ramp': return np.linspace(rng.uniform(2,20),rng.uniform(2,20),NBLK)
    n=rng.integers(1,4); c=np.sort(rng.choice(np.arange(3,18),n,replace=False)); y=np.empty(NBLK)
    for a,b in zip(np.r_[0,c],np.r_[c,NBLK]): y[a:b]=rng.uniform(2,20)
    return y
def make(mod,sps,alpha,ebn0,rng,shaped=False,gains=0,h=0.7):
    nb=NB*NBLK; N=nb*sps; bits=rng.integers(0,2,nb); n=np.arange(N)
    tau=rng.uniform(-.5,.5)*sps
    if mod=='PCMFM':
        t=(n-tau)/sps; b=np.r_[rng.integers(0,2),bits,rng.integers(0,2)]*2-1
        k=np.floor(t).astype(int)+1; k=np.clip(k,0,nb+1)
        c=np.r_[0,np.cumsum(b)]; x=np.exp(1j*np.pi*h*(c[k]+b[k]*(t-np.floor(t))))
    else:
        if mod=='BPSK': a=(2*bits-1).astype(complex); L=sps
        else: a=((2*bits[::2]-1)+1j*(2*bits[1::2]-1))/np.sqrt(2); L=2*sps
        up=np.zeros(N,complex); up[::L]=a; sp=20
        # symbol centre at (k+0.5)L + tau
        tt=np.arange(-sp*L,sp*L+1); p=rrc_t((tt-L/2-tau)/L,alpha)
        x=fftconvolve(up,p)[sp*L:sp*L+N]
        x/=np.sqrt(np.mean(np.abs(x)**2))
    w=(rng.normal(size=N)+1j*rng.normal(size=N))/np.sqrt(2)
    if shaped:
        bw=(1+alpha)/2/(sps*(2 if mod=='QPSK' else 1)) if mod!='PCMFM' else .75/sps
        fc=min(bw*rng.uniform(1.25,1.8),.45); f=firwin(301,2*fc,window=('kaiser',6)); w=fftconvolve(w,f,mode='same')
    sig=np.repeat(np.sqrt(sps/10**(ebn0/10)),NB*sps)
    cfo=rng.uniform(-.02,.02)/sps
    r=x*np.exp(1j*(2*np.pi*cfo*n+rng.uniform(0,2*np.pi)))+sig*w
    g=np.full(N,10**(rng.uniform(-1,1)))
    for _ in range(gains): g[rng.integers(int(.05*N),int(.95*N)):]*=10**(rng.choice([-1,1])*rng.uniform(2,8)/20)
    return (r*g).astype(np.complex64),dict(tau=tau,cfo=cfo,bits=bits)
