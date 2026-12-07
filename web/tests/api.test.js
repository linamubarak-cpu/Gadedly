// API smoke test across all five roles. Start the server on a FRESH database, then: BASE=http://localhost:3000 node tests/api.test.js
const B=process.env.BASE||'http://localhost:3000';
const call=async(m,u,t,b)=>{const r=await fetch(B+u,{method:m,headers:{'Content-Type':'application/json',...(t?{Authorization:'Bearer '+t}:{})},body:b?JSON.stringify(b):undefined});const j=await r.json();if(!r.ok)throw new Error(m+' '+u+' → '+r.status+' '+j.error);return j;};
const login=async(e,p)=>(await call('POST','/api/auth/login',null,{email:e,password:p})).token;
(async()=>{
 const c=await login('customer@gadedly.com','demo1234'), o=await login('raytex@gadedly.com','store1234'), k=await login('karim@gadedly.com','craft1234'), d=await login('designer@gadedly.com','design1234'), a=await login('admin@gadedly.com','admin1234');
 await call('PUT','/api/cart',c,{items:[{kind:'fabric',fabricId:'f03',meters:3}]});
 const {orders}=await call('POST','/api/orders',c,{address:'12 Nile Corniche, Cairo',phone:'+20 111 222 3333',method:'cod'}); const id=orders[0].id; console.log('placed',id,orders[0].total);
 try{await call('PATCH','/api/orders/'+id,k,{action:'advance'});console.log('BAD craftsman saw')}catch(e){console.log('ok craftsman blocked:',e.message.slice(-40))}
 await call('PATCH','/api/orders/'+id,o,{action:'advance'});
 try{await call('PATCH','/api/orders/'+id,o,{action:'advance'})}catch(e){console.log('ok needs craftsman:',e.message.slice(-45))}
 await call('PATCH','/api/orders/'+id,o,{action:'assign',personId:'p1'});
 await call('PATCH','/api/orders/'+id,o,{action:'advance'});
 for(let i=0;i<4;i++) await call('PATCH','/api/orders/'+id,k,{action:'advance'});
 await call('POST','/api/orders/'+id+'/messages',c,{text:'Thanks!'});
 await call('POST','/api/orders/'+id+'/review',c,{rating:5,text:'Beautiful work'});
 const od=(await call('GET','/api/orders/'+id,c)).order; console.log('status',od.status,'reviews',(await call('GET','/api/reviews?type=craftsman&id=p1')).reviews.length);
 const {booking}=await call('POST','/api/bookings',c,{kind:'designer',providerId:'d1',date:'Sun 30/11',slot:'2:00 PM',note:'Salon'});
 await call('PATCH','/api/bookings/'+booking.id,d,{action:'accept'});
 await call('PATCH','/api/bookings/'+booking.id,d,{action:'recommend',response:'Use sage tones',recommendations:['f13']});
 await call('PATCH','/api/bookings/'+booking.id,d,{action:'complete'});
 await call('POST','/api/bookings/'+booking.id+'/review',c,{rating:4,text:'Great advice'});
 console.log('designer bookings',(await call('GET','/api/bookings',d)).bookings.length,'karim orders',(await call('GET','/api/orders',k)).orders.length,'raytex orders',(await call('GET','/api/orders',o)).orders.length);
 console.log('notifs karim',(await call('GET','/api/notifications',k)).notifications.length,'store',(await call('GET','/api/notifications',o)).notifications.length);
 const st=await call('GET','/api/admin/stats',a); console.log('admin gmv',st.gmv,'orders',st.orders,'bookings',st.bookings);
 const r=await fetch(B+'/api/export.xlsx?token='+a); console.log('xlsx',r.status,(await r.arrayBuffer()).byteLength);
})().catch(e=>{console.error('FAIL',e.message);process.exit(1)});
